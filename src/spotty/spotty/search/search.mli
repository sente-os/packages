(** What Spotty offers for a query, and in which order. *)

val find : ?limit:int -> query:string -> name:('a -> string) -> 'a list -> 'a list
(** [find ~query ~name items] is the items whose [name] holds [query], in any case:
    first those whose name starts with it, then those with a word that does
    (after a space, or a capital after a small letter, as "Saver" in
    "ScreenSaver"), then those that hold it elsewhere; each group by name.
    At most [limit], nine by default, as many as a palette gives keys to. A
    query of spaces alone finds nothing. *)
