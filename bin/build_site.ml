let rec ensure_dir path =
  if not (Sys.file_exists path) then begin
    let parent = Filename.dirname path in
    if parent <> path then ensure_dir parent;
    Unix.mkdir path 0o755
  end

let write_file path contents =
  ensure_dir (Filename.dirname path);
  Out_channel.with_open_bin path (fun channel -> output_string channel contents)

let site_origin = "https://www.iso2t.com"

type site = { output : string; mutable page_urls : string list }

let write_page site route ~title ~body =
  let url = site_origin ^ "/" ^ route in
  let page = Views.page ~title ~canonical:url ~body in
  write_file (Filename.concat site.output (route ^ "index.html")) page;
  site.page_urls <- url :: site.page_urls

let publish_sitemap site =
  write_file (Filename.concat site.output "sitemap.xml")
    (Views.sitemap (List.sort String.compare site.page_urls));
  write_file (Filename.concat site.output "robots.txt")
    ("User-agent: *\nAllow: /\n\nSitemap: " ^ site_origin ^ "/sitemap.xml\n")

let valid_slug slug =
  slug <> "" &&
  String.for_all (function
    | 'a' .. 'z' | '0' .. '9' | '-' -> true
    | _ -> false) slug

let publish_contact site =
  let route = "contact/" in
  let directory = Filename.concat site.output route in
  List.iter (fun (path, contents) ->
    write_file (Filename.concat directory path) contents) Contact_assets.files;
  let games = Contact_assets.files |> List.filter_map (fun (path, _) ->
    match String.split_on_char '/' path with
    | ["games"; name; "index.js"] -> Some name
    | _ -> None)
  in
  let body = Views.contact ~games:(String.concat "/" games) in
  write_page site route ~title:"Contact · iso2t" ~body

type section = { directory : string; heading : string; anchor : string }

let writing_sections = [
  { directory = "posts"; heading = "Blog"; anchor = "writing-title" };
  { directory = "manuscripts"; heading = "Manuscripts"; anchor = "manuscripts" };
]

let publish_entry site section source filename =
  let slug = Filename.chop_suffix filename ".md" in
  if not (valid_slug slug) then
    failwith ("Use lowercase letters, digits, or hyphens in " ^ filename);

  let { Post.title; date; markdown } = Post.read (Filename.concat source filename) in
  let body, headings = Markdown.render markdown in
  let article = Views.article ~title ~date ~body ~headings
      ~directory:section.directory ~anchor:section.anchor in
  let route = section.directory ^ "/" ^ slug ^ "/" in
  write_page site route ~title ~body:article;
  date, Views.entry_link ~route ~title ~date

let newest_first (left_date, _) (right_date, _) =
  match left_date, right_date with
  | Some left, Some right ->
      Option.compare Ptime.compare right.Post.timestamp left.Post.timestamp
  | Some _, None -> -1
  | None, Some _ -> 1
  | None, None -> 0

let publish_section content site section =
  let source = Filename.concat content section.directory in
  ensure_dir (Filename.concat site.output section.directory);
  let links =
    Sys.readdir source |> Array.to_list
    |> List.filter (fun name -> Filename.check_suffix name ".md")
    |> List.sort String.compare
    |> List.map (publish_entry site section source)
    |> List.stable_sort newest_first  (* Keep filename order for ties. *)
    |> List.map snd |> String.concat "\n"
  in
  Views.writing_index ~anchor:section.anchor ~heading:section.heading ~links

let () =
  if Array.length Sys.argv <> 3 then begin
    prerr_endline "Usage: build_site CONTENT_DIR NEW_OUTPUT_DIR";
    exit 2
  end;

  let content = Sys.argv.(1) in
  let output = Sys.argv.(2) in
  let sections = List.filter (fun section ->
    let path = Filename.concat content section.directory in
    Sys.file_exists path && Sys.is_directory path) writing_sections in
  if sections = [] then begin
    Printf.eprintf "Expected posts/ or manuscripts/ in %s. Pass the writing checkout as CONTENT_DIR.\n" content;
    exit 2
  end;
  if Sys.file_exists output then
    failwith ("Choose a fresh output directory: " ^ output);

  let site = { output; page_urls = [] } in
  let body = List.map (publish_section content site) sections |> String.concat "\n" in
  write_page site "" ~title:"iso2t" ~body;
  write_file (Filename.concat output "outline.js") Outline_script.js;
  publish_contact site;
  publish_sitemap site
