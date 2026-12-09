import argparse;

struct cmd1
{
    @(PositionalArgument.Optional)
    string[] files;
}
struct cmd2 {}

struct T
{
    string foo;  // common argument for all subcommands

    SubCommand!(cmd1, cmd2) cmd;
}

T t;

// Named arguments of the parent command are accepted after a subcommand
assert(CLI!T.parseArgs(t, ["cmd1","--foo","FOO"]));
assert(t == T("FOO",typeof(T.cmd)(cmd1.init)));

// "cmd2" is not a subcommand of "cmd1", so it is a value for "files" argument
t = T.init;
assert(CLI!T.parseArgs(t, ["cmd1","a","cmd2"]));
assert(t == T("",typeof(T.cmd)(cmd1(["a","cmd2"]))));

// "cmd1" is not a subcommand of "cmd2", and there is no argument that can take it as a value
t = T.init;
assert(!CLI!T.parseArgs(t, ["cmd2","cmd1"])); // Unrecognized arguments: ["cmd1"]
