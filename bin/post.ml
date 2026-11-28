type date = { text : string; timestamp : Ptime.t option }
type t = { title : string; date : date option; markdown : string }

let parse_date text =
  let value = if String.length text = 10 then text ^ "T00:00:00Z" else text in
  let timestamp = match Ptime.of_rfc3339 ~strict:true value with
    | Ok (instant, _, _) -> Some instant
    | Error _ -> None
  in
  { text; timestamp }

let invalid path message = failwith (path ^ ": " ^ message)

let is_delimiter line =
  String.starts_with ~prefix:"---" line && String.trim line = "---"

let read_front_matter path input =
  let rec collect lines =
    match In_channel.input_line input with
    | Some line when is_delimiter line -> String.concat "\n" (List.rev lines)
    | Some line -> collect (line :: lines)
    | None -> invalid path "missing closing --- for YAML front matter"
  in
  let fields =
    match Yaml.yaml_of_string (collect []) with
    | Ok (`O mapping) -> mapping.m_members
    | Ok _ -> invalid path "front matter must be a YAML mapping"
    | Error (`Msg message) -> invalid path ("invalid YAML front matter: " ^ message)
  in
  let field name =
    let values = List.filter_map (function
      | `Scalar key, value when key.Yaml.value = name -> Some value
      | _ -> None) fields
    in
    match values with
    | [] -> None
    | [`Scalar scalar] ->
        let text = String.trim scalar.value in
        if text = "" then invalid path ("empty front-matter field: " ^ name);
        Some text
    | [_] -> invalid path ("expected a scalar for front-matter field: " ^ name)
    | _ -> invalid path ("duplicate front-matter field: " ^ name)
  in
  field "title", Option.map parse_date (field "date")

let heading_title line =
  if String.starts_with ~prefix:"# " line then
    Some (String.sub line 2 (String.length line - 2) |> String.trim)
  else None

let rec opening_heading input =
  match In_channel.input_line input with
  | Some line when String.trim line = "" -> opening_heading input
  | Some line -> heading_title line
  | None -> None

let read path =
  In_channel.with_open_bin path (fun input ->
    let first = Option.value (In_channel.input_line input) ~default:"" in
    let first =
      if String.starts_with ~prefix:"\xEF\xBB\xBF" first then
        String.sub first 3 (String.length first - 3)
      else first
    in
    let title, date =
      if is_delimiter first then begin
        let title, date = read_front_matter path input in
        let body_start = In_channel.pos input in
        let heading = opening_heading input in
        match title with
        | Some _ ->
            (* An existing post can keep its matching # title below the header. *)
            if heading <> title then In_channel.seek input body_start;
            title, date
        | None -> heading, date
      end else heading_title first, None
    in
    let title = match title with
      | Some "" -> invalid path "empty post title"
      | Some title -> title
      | None -> invalid path "supply a front-matter title or an opening # title"
    in
    { title; date; markdown = In_channel.input_all input })
