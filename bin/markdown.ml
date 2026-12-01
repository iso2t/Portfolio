open Cmarkit
module Html = Cmarkit_renderer.Context

type heading = { id : string; label : string; children : heading list }

let unique_id used base =
  let base = if base = "" then "section" else base in
  let rec choose suffix =
    let id = if suffix = 0 then base else base ^ "-" ^ string_of_int suffix in
    if Hashtbl.mem used id then choose (suffix + 1)
    else (Hashtbl.add used id (); id)
  in
  choose 0

(* The renderer collects headings in reverse order, so each section's
   subsections are already available when we reach their parent. *)
let rec nest_headings children sections = function
  | [] -> children @ sections
  | (3, heading) :: rest -> nest_headings (heading :: children) sections rest
  | (_, heading) :: rest ->
      nest_headings [] ({ heading with children } :: sections) rest

let render markdown =
  let used = Hashtbl.create 16 and headings = ref [] in
  let block context = function
    | Block.Heading (heading, _) ->
        let inline = Block.Heading.inline heading in
        let label =
          Inline.to_plain_text ~break_on_soft:false inline
          |> List.map (String.concat "") |> String.concat " "
          |> String.map (fun c -> if c <= ' ' then ' ' else c) |> String.trim
        in
        if label = "" then false else begin
          let level = Block.Heading.level heading in
          let id = unique_id used (Inline.id (Inline.Text (label, Meta.none))) in
          if level = 2 || level = 3 then
            headings := (level, { id; label; children = [] }) :: !headings;
          let tag = "h" ^ string_of_int level in
          Html.string context ("<" ^ tag ^ " id=\"");
          Cmarkit_html.html_escaped_string context id;
          Html.string context "\" tabindex=\"-1\">";
          Html.inline context inline;
          Html.string context ("</" ^ tag ^ ">\n");
          true
        end
    | _ -> false
  in
  let renderer = Cmarkit_renderer.compose (Cmarkit_html.renderer ~safe:true ())
      (Cmarkit_renderer.make ~block ()) in
  let body = Cmarkit_renderer.doc_to_string renderer (Doc.of_string markdown) in
  body, nest_headings [] [] !headings
