(* What the cross-compiler must get right, run in the system by make
   os-ocaml-try: each check raises on a wrong answer, and the last line is
   printed only when all have passed. *)

let check name ok =
  if not ok then failwith name;
  Printf.printf "%s: ok\n%!" name

let rec fib n = if n < 2 then n else fib (n - 1) + fib (n - 2)

(* unix: a child process, its output, its exit status. *)
let unix () =
  let out, into = Unix.pipe ~cloexec:true () in
  let pid =
    Unix.create_process "uname" [| "uname"; "-s"; "-m" |] Unix.stdin into
      Unix.stderr
  in
  Unix.close into;
  let line = In_channel.input_line (Unix.in_channel_of_descr out) in
  let _, status = Unix.waitpid [] pid in
  check "unix: a child process"
    ((line = Some "Haiku arm64" || line = Some "Haiku x86_64")
    && status = Unix.WEXITED 0);
  check "unix: the clock" (Unix.gettimeofday () > 1.7e9)

(* unix: a socket on the loopback, served by a thread. *)
let sockets () =
  let server = Unix.socket ~cloexec:true PF_INET SOCK_STREAM 0 in
  Unix.bind server (ADDR_INET (Unix.inet_addr_loopback, 0));
  Unix.listen server 1;
  let serve () =
    let peer, _ = Unix.accept ~cloexec:true server in
    ignore (Unix.write_substring peer "hello" 0 5);
    Unix.close peer
  in
  let thread = Thread.create serve () in
  let ic = Unix.open_connection (Unix.getsockname server) |> fst in
  let said = In_channel.input_all ic in
  Thread.join thread;
  check "unix: a socket, served by a thread" (said = "hello")

(* threads: a mutex and a condition, between threads that take turns. *)
let threads () =
  let m = Mutex.create () and turned = Condition.create () in
  let turn = ref 0 in
  let player i () =
    for round = 0 to 99 do
      Mutex.lock m;
      while !turn <> (round * 4) + i do Condition.wait turned m done;
      incr turn;
      Condition.broadcast turned;
      Mutex.unlock m
    done
  in
  List.init 4 (fun i -> Thread.create (player i) ()) |> List.iter Thread.join;
  check "threads: turns" (!turn = 400)

(* domains: work in parallel, one atomic, and the garbage collector of them
   all, stopped together by each minor collection. *)
let domains () =
  let hits = Atomic.make 0 in
  let work i =
    let kept = ref [] in
    for n = 1 to 200_000 do
      Atomic.incr hits;
      kept := Array.make 8 n :: (if n mod 1_000 = 0 then [] else !kept)
    done;
    Gc.full_major ();
    fib (25 + i)
  in
  let sums = List.init 4 (fun i -> Domain.spawn (fun () -> work i)) in
  let sums = List.map Domain.join sums in
  check "domains: results" (sums = [ 75025; 121393; 196418; 317811 ]);
  check "domains: an atomic" (Atomic.get hits = 800_000)

(* What the arm64 runtime does in assembly: effects, exceptions raised in C
   and floating point. *)
type _ Effect.t += Ask : int -> int Effect.t

let runtime () =
  let answer =
    Effect.Deep.match_with
      (fun () -> Effect.perform (Ask 20) + 1)
      ()
      { retc = Fun.id;
        exnc = raise;
        effc =
          (fun (type a) (e : a Effect.t) ->
            match e with
            | Ask n ->
                Some (fun (k : (a, _) Effect.Deep.continuation) ->
                  Effect.Deep.continue k (n * 2))
            | _ -> None) }
  in
  check "runtime: an effect" (answer = 41);
  check "runtime: an exception from C"
    (match Unix.stat "/no/such/file" with
    | _ -> false
    | exception Unix.Unix_error (ENOENT, _, _) -> true);
  let rec deep n = if n = 0 then 0 else 1 + deep (n - 1) in
  check "runtime: a deep stack" (deep 1_000_000 = 1_000_000);
  check "runtime: floats"
    (Printf.sprintf "%.6f" (sin 1.0 +. sqrt 2.0) = "2.255685")

let () =
  unix ();
  sockets ();
  threads ();
  domains ();
  runtime ();
  print_endline "ocaml-try: all passed"
