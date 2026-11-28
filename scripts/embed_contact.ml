(* Keep the generator self-contained, including each game's adjacent assets. *)
let root = Sys.argv.(1)

let rec emit_files prefix =
  let directory = Filename.concat root prefix in
  Sys.readdir directory |> Array.to_list |> List.sort String.compare
  |> List.iter (fun name ->
    if not (String.starts_with ~prefix:"." name) then begin
      let relative = prefix ^ name in
      let path = Filename.concat root relative in
      if Sys.is_directory path then emit_files (relative ^ "/")
      else
        let contents = In_channel.with_open_bin path In_channel.input_all in
        Printf.printf "  (%S, %S);\n" relative contents
    end)

let () =
  print_endline "let files = [";
  emit_files "";
  print_endline "]"
