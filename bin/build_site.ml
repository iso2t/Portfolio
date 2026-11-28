let rec ensure_dir path =
  if not (Sys.file_exists path) then begin
    let parent = Filename.dirname path in
    if parent <> path then ensure_dir parent;
    Unix.mkdir path 0o755
  end

let write_file path contents =
  ensure_dir (Filename.dirname path);
  Out_channel.with_open_bin path (fun channel -> output_string channel contents)

let write_page directory = write_file (Filename.concat directory "index.html")

let valid_slug slug =
  slug <> "" &&
  String.for_all (function
    | 'a' .. 'z' | '0' .. '9' | '-' -> true
    | _ -> false) slug

let publish_contact output =
  let directory = Filename.concat output "contact" in
  List.iter (fun (path, contents) ->
    write_file (Filename.concat directory path) contents) Contact_assets.files;
  let games = Contact_assets.files |> List.filter_map (fun (path, _) ->
    match String.split_on_char '/' path with
    | ["games"; name; "index.js"] -> Some name
    | _ -> None)
  in
  let body = Views.contact ~games:(String.concat "/" games) in
  write_page directory (Views.page ~title:"Contact · iso2t" ~body)

let publish_post source destination filename =
  let slug = Filename.chop_suffix filename ".md" in
  if not (valid_slug slug) then
    failwith ("Use lowercase letters, digits, or hyphens in " ^ filename);

  let { Post.title; date; markdown } = Post.read (Filename.concat source filename) in
  let body = Cmarkit.Doc.of_string markdown |> Cmarkit_html.of_doc ~safe:true in
  let html = Views.page ~title ~body:(Views.article ~title ~date ~body) in
  write_page (Filename.concat destination slug) html;
  date, Views.post_link ~slug ~title ~date

let newest_first (left_date, _) (right_date, _) =
  match left_date, right_date with
  | Some left, Some right ->
      Option.compare Ptime.compare right.Post.timestamp left.Post.timestamp
  | Some _, None -> -1
  | None, Some _ -> 1
  | None, None -> 0

let () =
  if Array.length Sys.argv <> 3 then begin
    prerr_endline "Usage: build_site CONTENT_DIR NEW_OUTPUT_DIR";
    exit 2
  end;

  let source = Filename.concat Sys.argv.(1) "posts" in
  let output = Sys.argv.(2) in
  if not (Sys.file_exists source && Sys.is_directory source) then begin
    Printf.eprintf "Expected a posts directory at %s. Pass the writing checkout as CONTENT_DIR.\n" source;
    exit 2
  end;
  if Sys.file_exists output then
    failwith ("Choose a fresh output directory: " ^ output);

  let filenames =
    Sys.readdir source |> Array.to_list
    |> List.filter (fun name -> Filename.check_suffix name ".md")
    |> List.sort String.compare
  in
  ensure_dir output;
  let destination = Filename.concat output "posts" in
  ensure_dir destination;
  let links =
    List.map (publish_post source destination) filenames
    |> List.stable_sort newest_first  (* Keep filename order for ties. *)
    |> List.map snd
  in
  let body = Views.index ~links:(String.concat "\n" links) in
  write_page output (Views.page ~title:"iso2t" ~body);
  publish_contact output
