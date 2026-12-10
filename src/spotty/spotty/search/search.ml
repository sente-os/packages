type closeness = Name_start | Word_start | Inside

let rank = function Name_start -> 0 | Word_start -> 1 | Inside -> 2

let is_lower c = Char.equal (Char.lowercase_ascii c) c && not (Char.equal (Char.uppercase_ascii c) c)
let is_upper c = Char.equal (Char.uppercase_ascii c) c && not (Char.equal (Char.lowercase_ascii c) c)

(* Where a word starts in a name as a person reads it: its first letter,
   after a space, or a capital after a small letter. *)
let starts_word name i =
  i = 0 || Char.equal name.[i - 1] ' ' || (is_upper name.[i] && is_lower name.[i - 1])

let closeness ~query name =
  let lower = String.lowercase_ascii name in
  let length = String.length query in
  let holds_at i = String.equal (String.sub lower i length) query in
  (* The nearest place it is held: a later one may start a word. *)
  let rec nearest i found =
    if i + length > String.length name then found
    else if not (holds_at i) then nearest (i + 1) found
    else if i = 0 then Some Name_start
    else if starts_word name i then Some Word_start
    else nearest (i + 1) (Some Inside)
  in
  nearest 0 None

let find ?(limit = 9) ~query ~name items =
  let query = String.lowercase_ascii (String.trim query) in
  if String.equal query "" then []
  else
    List.filter_map
      (fun item -> Option.map (fun c -> (rank c, item)) (closeness ~query (name item)))
      items
    |> List.stable_sort (fun (a, x) (b, y) ->
           match Int.compare a b with 0 -> String.compare (name x) (name y) | n -> n)
    |> List.filteri (fun i _ -> i < limit)
    |> List.map snd
