import argparse;

struct T
{
    @NamedArgument
    bool color;                     // --color and --no-color

    @(NamedArgument.Negatable(false))
    bool force;                     // --force only

    @(NamedArgument("no-cache").Negatable(false))
    bool noCache;                   // --no-cache only
}

T t;
assert(CLI!T.parseArgs(t, ["--no-color","--no-cache"]));
assert(!t.color);
assert(t.noCache);

assert(!CLI!T.parseArgs(t, ["--no-force"]));     // Unrecognized arguments
assert(!CLI!T.parseArgs(t, ["--no-no-cache"]));  // Unrecognized arguments
