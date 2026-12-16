(* What the cross-built libraries must get right, run in the system by make
   os-ocaml-libs-try with a host to fetch a page from: each check raises on a
   wrong answer, and the last line is printed only when all have passed. *)

let check name ok =
  if not ok then failwith name;
  Printf.printf "%s: ok\n%!" name

(* A TCP connection within the program, two fibers at either end. *)
let loopback net =
  Eio.Switch.run @@ fun sw ->
  let server =
    Eio.Net.listen ~sw ~backlog:1 net
      (`Tcp (Eio.Net.Ipaddr.V4.loopback, 0))
  in
  let said = String.init 300_000 (fun i -> Char.chr (i land 255)) in
  let heard = ref "" in
  Eio.Fiber.both
    (fun () ->
      let peer, _ = Eio.Net.accept ~sw server in
      heard := Eio.Flow.read_all peer)
    (fun () ->
      let peer = Eio.Net.connect ~sw net (Eio.Net.listening_addr server) in
      Eio.Flow.copy_string said peer;
      Eio.Flow.shutdown peer `Send);
  check "eio: a connection on the loopback" (String.equal !heard said)

(* A page over the network, its host looked up by name. *)
let page net clock host =
  let answer =
    Eio.Time.with_timeout_exn clock 20. @@ fun () ->
    Eio.Net.with_tcp_connect ~host ~service:"80" net @@ fun flow ->
    Eio.Flow.copy_string
      (Printf.sprintf "GET / HTTP/1.1\r\nHost: %s\r\nConnection: close\r\n\r\n"
         host)
      flow;
    Eio.Flow.read_all flow
  in
  check ("eio: a page from " ^ host) (String.starts_with ~prefix:"HTTP/1.1 " answer)

let files fs process =
  let ( / ) = Eio.Path.( / ) in
  let dir = fs / "/tmp/ocaml-libs-try.d" in
  Eio.Path.rmtree ~missing_ok:true dir;
  Eio.Path.mkdir ~perm:0o700 dir;
  Eio.Path.save ~create:(`Exclusive 0o600) (dir / "a") "hello";
  check "eio: a file" (Eio.Path.load (dir / "a") = "hello");
  check "eio: a folder" (Eio.Path.read_dir dir = [ "a" ]);
  Eio.Path.rmtree dir;
  check "eio: a process"
    (Eio.Process.parse_out process Eio.Buf_read.line [ "uname"; "-s" ]
    = "Haiku")

let clocks clock mono =
  let start = Eio.Time.Mono.now mono in
  Eio.Time.sleep clock 0.2;
  let took = Mtime.Span.to_float_ns (Mtime.span start (Eio.Time.Mono.now mono)) in
  check "mtime: a fifth of a second" (took > 0.19e9 && took < 2e9);
  check "mtime: its own clock" (Mtime.to_uint64_ns (Mtime_clock.now ()) > 0L);
  let (year, _, _), _ = Ptime.to_date_time (Ptime_clock.now ()) in
  check "ptime: this year" (year >= 2026)

let domains manager =
  let sum =
    Eio.Domain_manager.run manager (fun () ->
        List.fold_left ( + ) 0 (List.init 1_000 Fun.id))
  in
  check "eio: a domain" (sum = 499_500);
  let bytes = Cstruct.create 32 in
  ignore (bytes : Cstruct.t)

let random secure =
  let bytes = Cstruct.create 1_000 in
  Eio.Flow.read_exact secure bytes;
  check "eio: random bytes" (Cstruct.to_string bytes <> String.make 1_000 '\000')

(* Pure OCaml, and checkseum's C under zlib's. *)
let pure () =
  let json = Yojson.Safe.from_string {|{"a": [1, 2.5, "x"]}|} in
  check "yojson"
    (json = `Assoc [ ("a", `List [ `Int 1; `Float 2.5; `String "x" ]) ]);
  check "cmarkit"
    (Cmarkit_html.of_doc ~safe:true (Cmarkit.Doc.of_string "# Hi")
    = "<h1>Hi</h1>\n");
  let text = String.concat "," (List.init 5_000 string_of_int) in
  let deflated =
    Zipc_deflate.zlib_compress text |> Result.get_ok |> snd
  in
  let i = De.bigstring_create De.io_buffer_size in
  let o = De.bigstring_create De.io_buffer_size in
  let allocate bits = De.make_window ~bits in
  let fed = ref 0 and inflated = Buffer.create 30_000 in
  let refill buffer =
    let n = Int.min (Bigarray.Array1.dim buffer) (String.length deflated - !fed) in
    for k = 0 to n - 1 do buffer.{k} <- deflated.[!fed + k] done;
    fed := !fed + n;
    n
  in
  let flush buffer n =
    for k = 0 to n - 1 do Buffer.add_char inflated buffer.{k} done
  in
  (match Zl.Higher.uncompress ~allocate ~refill ~flush i o with
  | Ok () -> ()
  | Error (`Msg why) -> failwith why);
  check "zipc, read by decompress" (Buffer.contents inflated = text)

let () =
  Logs.set_reporter (Logs_fmt.reporter ());
  Logs.set_level (Some Logs.Info);
  pure ();
  Eio_main.run @@ fun env ->
  loopback env#net;
  files env#fs env#process_mgr;
  clocks env#clock env#mono_clock;
  domains env#domain_mgr;
  random env#secure_random;
  Array.iteri (fun i host -> if i > 0 then page env#net env#clock host) Sys.argv;
  Logs.info (fun m -> m "ocaml-libs-try: all passed on %s" env#backend_id)
