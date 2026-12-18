module argparse;


public import argparse.api.ansi;
public import argparse.api.argument;
public import argparse.api.argumentgroup;
public import argparse.api.cli;
public import argparse.api.command;
public import argparse.api.enums;
public import argparse.api.restriction;
public import argparse.api.subcommand;

public import argparse.config;
public import argparse.defaulthelpprinter;
public import argparse.help;
public import argparse.helpinfo;
public import argparse.helpprinter;
public import argparse.param;
public import argparse.result;
public import argparse.style;


///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

version(unittest)
{
    import argparse.style;
    import argparse.internal.command : createCommand;
    import argparse.internal.commandinfo : getTopLevelCommandInfo;
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

unittest
{
    struct T
    {
        @NamedArgument
        int a;
        @(NamedArgument.Optional)
        int b;
        @(NamedArgument.Required)
        int c;
        @NamedArgument
        int d;
        @(NamedArgument.Required)
        int e;
        @NamedArgument
        int f;
    }

    enum Config config = { addHelpArgument: false };

    T receiver;
    auto a = createCommand!config(receiver, getTopLevelCommandInfo!T(config));
    assert(a.arguments.requiredGroup.argIndex == [2,4]);
    assert(a.arguments.argsNamedShort == ["a":0LU, "b":1LU, "c":2LU, "d":3LU, "e":4LU, "f":5LU]);
    assert(a.arguments.argsPositional == []);
}

unittest
{
    struct T
    {
        int a,b,c,d,e,f;
    }

    enum Config config = { addHelpArgument: false };

    T receiver;
    auto a = createCommand!config(receiver, getTopLevelCommandInfo!T(config));
    assert(a.arguments.requiredGroup.argIndex == []);
    assert(a.arguments.argsNamedShort == ["a":0LU, "b":1LU, "c":2LU, "d":3LU, "e":4LU, "f":5LU]);
    assert(a.arguments.argsPositional == []);
}

unittest
{
    struct T
    {
        @PositionalArgument(0) int a;
        @PositionalArgument(1) int b;
    }
    T t;
    assert(CLI!T.parseArgs(t, ["1","2"]));
    assert(t == T(1,2));
}

unittest
{
    struct T
    {
        @PositionalArgument() int a;
        @PositionalArgument() int b;
    }
    T t;
    assert(CLI!T.parseArgs(t, ["1","2"]));
    assert(t == T(1,2));
}

unittest
{
    struct T
    {
        @PositionalArgument int a;
        @PositionalArgument int b;
    }
    T t;
    assert(CLI!T.parseArgs(t, ["1","2"]));
    assert(t == T(1,2));
}

unittest
{
    struct T1
    {
        @(NamedArgument("1"))
        @(NamedArgument("2"))
        int a;
    }
    static assert(!__traits(compiles, { T1 t; enum c = createCommand!(Config.init)(t, getTopLevelCommandInfo!T1(Config.init)); }));

    struct T2
    {
        @(NamedArgument("1"))
        int a;
        @(NamedArgument("1"))
        int b;
    }
    static assert(!__traits(compiles, { T2 t; enum c = createCommand!(Config.init)(t, getTopLevelCommandInfo!T2(Config.init)); }));

    struct T3
    {
        @(PositionalArgument(0)) int a;
        @(PositionalArgument(0)) int b;
    }
    static assert(!__traits(compiles, { T3 t; enum c = createCommand!(Config.init)(t, getTopLevelCommandInfo!T3(Config.init)); }));

    struct T4
    {
        @(PositionalArgument(0)) int a;
        @(PositionalArgument(2)) int b;
    }
    static assert(!__traits(compiles, { T4 t; enum c = createCommand!(Config.init)(t, getTopLevelCommandInfo!T4(Config.init)); }));

    struct T5
    {
        @(PositionalArgument(0)) int[] a;
        @(PositionalArgument(1)) int b;
    }
    static assert(!__traits(compiles, { T5 t; enum c = createCommand!(Config.init)(t, getTopLevelCommandInfo!T5(Config.init)); }));
}

unittest
{
    struct params
    {
        int no_a;

        @(PositionalArgument(0, "a")
        .Description("Argument 'a'")
        .PreValidation((string s) { return s.length > 0;})
        .Validation((int a) { return a > 0;})
        )
        int a;

        int no_b;

        @(NamedArgument(["b", "boo"]).Description("Flag boo")
        .AllowNoValue(55)
        )
        int b;

        int no_c;
    }

    params receiver;
    auto a = createCommand!(Config.init)(receiver, getTopLevelCommandInfo!params(Config.init));
}

unittest
{
    auto test(TYPE)(string[] args)
    {
        enum Config config = { variadicNamedArgument: true };

        TYPE t;
        assert(CLI!(config, TYPE).parseArgs(t, args));
        return t;
    }

    struct T
    {
        @NamedArgument                 string x;
        @NamedArgument                 string foo;
        @(PositionalArgument.Optional) string a;
        @(PositionalArgument.Optional) string[] b;
    }
    assert(test!T(["--foo", "FOO", "-x", "X"]) == T("X", "FOO"));
    assert(test!T(["--foo=FOO", "-x=X"]) == T("X", "FOO"));
    assert(test!T(["--foo=FOO", "1", "-x=X"]) == T("X", "FOO", "1"));
    assert(test!T(["--foo=FOO", "1", "2", "3", "4"]) == T(string.init, "FOO", "1", ["2", "3", "4"]));
    assert(test!T(["-xX"]) == T("X"));

    struct T1
    {
        @PositionalArgument string[3] a;
        @PositionalArgument string[] b;
    }
    assert(test!T1(["1", "2", "3", "4", "5", "6"]) == T1(["1", "2", "3"], ["4", "5", "6"]));

    struct T2
    {
        bool foo = true;
    }
    assert(test!T2(["--no-foo"]) == T2(false));

    struct T3
    {
        @(PositionalArgument.Optional)
        string a = "not set";

        @(NamedArgument.Required)
        int b;
    }
    assert(test!T3(["-b", "4"]) == T3("not set", 4));
}

unittest
{
    struct T
    {
        @NamedArgument("no-color")
        bool noColor;

        @(NamedArgument.Negatable(false))
        bool force;

        @NamedArgument
        bool verbose;

        @NamedArgument("version")
        void showVersion() { versionShown = true; }

        bool versionShown;
    }

    auto test(string[] args)
    {
        T t;
        assert(CLI!T.parseArgs(t, args));
        return t;
    }

    assert(test(["--no-color"]).noColor);
    assert(!test(["--no-color", "--no-no-color"]).noColor);
    assert(!test(["--verbose", "--no-verbose"]).verbose);
    assert(test(["--version"]).versionShown);

    foreach(arg; ["--no-force", "--no-version"])
    {
        T t;
        assert(CLI!T.parseArgs(t, [arg]).isError("Unrecognized arguments", arg));
        assert(!t.versionShown);
    }
}

unittest
{
    struct T
    {
        @(NamedArgument.Negatable)
        void f() {}
    }

    T t;
    assert(!__traits(compiles, CLI!T.parseArgs(t, [])));
}

unittest
{
    struct T
    {
        @NamedArgument("b","boo")
        bool b;
    }

    auto test(string[] args)
    {
        T t;
        assert(CLI!T.parseArgs(t, args));
        return t;
    }

    assert(test(["-b"]) == T(true));
    assert(test(["-b=true"]) == T(true));
    assert(test(["-b=false"]) == T(false));
    assert(test(["--no-b"]) == T(false));
    assert(test(["--boo"]) == T(true));
    assert(test(["--boo=true"]) == T(true));
    assert(test(["--boo=false"]) == T(false));
    assert(test(["--no-boo"]) == T(false));

    {
        T t;

        assert(CLI!T.parseArgs(t,["-b", "true"]).isError("Unrecognized arguments","true"));
        assert(CLI!T.parseArgs(t,["-b", "false"]).isError("Unrecognized arguments","false"));
        assert(CLI!T.parseArgs(t,["--boo","true"]).isError("Unrecognized arguments","true"));
        assert(CLI!T.parseArgs(t,["--boo","false"]).isError("Unrecognized arguments","false"));
    }
}

unittest
{
    struct T
    {
        struct cmd1 { string a; }
        struct cmd2
        {
            @NamedArgument
            string b;

            @(PositionalArgument.Optional)
            string[] args;
        }

        string c;
        string d;

        SubCommand!(cmd1, cmd2) cmd;
    }

    {
        T t;
        assert(CLI!T.parseArgs(t, ["-c","C","cmd2","-b","B"]));
        assert(t == T("C",null,typeof(T.cmd)(T.cmd2("B"))));
    }
    {
        T t;
        assert(CLI!T.parseArgs(t, ["-c","C","cmd2","--","-b","B"]));
        assert(t == T("C",null,typeof(T.cmd)(T.cmd2("",["-b","B"]))));
    }
}

unittest
{
    struct T
    {
        struct cmd1 {}
        struct cmd2 {}

        SubCommand!(cmd1, cmd2) cmd;
    }

    {
        T t;
        assert(CLI!T.parseArgs(t, ["cmd1"]));
        assert(t == T(typeof(T.cmd)(T.cmd1.init)));
    }
    {
        T t;
        assert(CLI!T.parseArgs(t, ["cmd2"]));
        assert(t == T(typeof(T.cmd)(T.cmd2.init)));
    }
    {
        T t;
        assert(CLI!T.parseArgs(t, []));
        assert(!t.cmd.isSet);
    }
}

unittest
{
    class T
    {
        static class cmd1 {string a;}
        static class cmd2 {string b;}

        SubCommand!(cmd1, cmd2) cmd;
    }

    {
        auto t = new T;
        assert(CLI!T.parseArgs(t, ["cmd1","-a","a"]));
        t.cmd.matchCmd!(
                (T.cmd1 _) => assert(_.a == "a"),
                (_) => assert(false)
        );
    }
    {
        auto t = new T;
        assert(CLI!T.parseArgs(t, ["cmd2","-b","b"]));
        t.cmd.matchCmd!(
                (T.cmd2 _) => assert(_.b == "b"),
                (_) => assert(false)
        );
    }
}

unittest
{
    struct T
    {
        struct cmd1 { string a; }
        struct cmd2 { string b; }

        string c;
        string d;

        SubCommand!(cmd1, Default!cmd2) cmd;
    }

    {
        T t;
        assert(CLI!T.parseArgs(t, ["-c","C","-b","B"]));
        assert(t == T("C",null,typeof(T.cmd)(T.cmd2("B"))));
    }
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

unittest
{
    enum Config config = { requireSubCommand: true, styling: Style.None };

    struct T
    {
        struct cmd1 { string a; }
        struct cmd2 { string b; }

        string c;

        SubCommand!(cmd1, cmd2) cmd;
    }

    // Subcommand is not required by default
    {
        T t;
        assert(CLI!T.parseArgs(t, ["-c","C"]));
        assert(t == T("C"));
    }
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, []).isError("Subcommand is required","cmd1","cmd2"));
        assert(!t.cmd.isSet);
    }
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["-c","C"]).isError("Subcommand is required","cmd1","cmd2"));
    }
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["-c","C","cmd2","-b","B"]));
        assert(t == T("C",typeof(T.cmd)(T.cmd2("B"))));
    }
}

unittest
{
    // @Optional opts the subcommand member out of Config.requireSubCommand
    enum Config config = { requireSubCommand: true, styling: Style.None };

    struct T
    {
        struct cmd1 { string a; }
        struct cmd2 { string b; }

        @Optional
        SubCommand!(cmd1, cmd2) cmd;
    }

    {
        T t;
        assert(CLI!(config, T).parseArgs(t, []));
        assert(!t.cmd.isSet);
    }
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["cmd1","-a","A"]));
        assert(t == T(typeof(T.cmd)(T.cmd1("A"))));
    }
    // ... and it is ignored when the requirement is off
    {
        T t;
        assert(CLI!T.parseArgs(t, []));
        assert(!t.cmd.isSet);
    }
}

unittest
{
    // @Optional() is accepted as well
    enum Config config = { requireSubCommand: true, styling: Style.None };

    struct T
    {
        struct cmd1 {}
        struct cmd2 {}

        @Optional()
        SubCommand!(cmd1, cmd2) cmd;
    }

    T t;
    assert(CLI!(config, T).parseArgs(t, []));
    assert(!t.cmd.isSet);
}

unittest
{
    // Default subcommand satisfies the requirement
    enum Config config = { requireSubCommand: true, styling: Style.None };

    struct T
    {
        struct cmd1 { string a; }
        struct cmd2 { string b; }

        SubCommand!(cmd1, Default!cmd2) cmd;
    }

    {
        T t;
        assert(CLI!(config, T).parseArgs(t, []));
        assert(t == T(typeof(T.cmd)(T.cmd2.init)));
    }
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["cmd1","-a","A"]));
        assert(t == T(typeof(T.cmd)(T.cmd1("A"))));
    }
}

unittest
{
    // Command without subcommands is not affected
    enum Config config = { requireSubCommand: true, styling: Style.None };

    struct T { string a; }

    T t;
    assert(CLI!(config, T).parseArgs(t, ["-a","A"]));
    assert(t == T("A"));
}

unittest
{
    // Subcommand is required on every level of the command stack
    enum Config config = { requireSubCommand: true, styling: Style.None };

    struct T
    {
        struct cmd1
        {
            struct sub1 {}
            struct sub2 {}

            SubCommand!(sub1, sub2) sub;
        }
        struct cmd2 {}

        SubCommand!(cmd1, cmd2) cmd;
    }

    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["cmd1"]).isError("Subcommand is required","sub1","sub2"));
    }
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["cmd1","sub2"]));
        assert(t == T(typeof(T.cmd)(T.cmd1(typeof(T.cmd1.sub)(T.cmd1.sub2.init)))));
    }
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["cmd2"]));
        assert(t == T(typeof(T.cmd)(T.cmd2.init)));
    }
}

unittest
{
    // Config.requireSubCommand together with Config.helpOnError shows help when no subcommand is provided
    @(Command("csa").Description("Generate a CSA"))
    struct CSACommand {}
    @(Command("sync-id").Description("Synchronize the ID"))
    struct SyncIDCommand {}

    @(Command("my-app-name").Description("Command line tool"))
    struct T
    {
        SubCommand!(CSACommand, SyncIDCommand) cmd;
    }

    {
        static string captured;

        enum Config config = {
            requireSubCommand: true,
            helpOnError: Config.HelpOnError.full,
            styling: Style.None,
            stylingMode: Config.StylingMode.off,
            helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
            errorHandler: (msg) { captured ~= "Error: " ~ msg ~ "\n"; },
        };

        T t;
        assert(CLI!(config, T).parseArgs(t, []).isError("Subcommand is required","csa","sync-id"));
        assert(captured == "Usage: my-app-name [-h] <command> [<args>]\n\n"~
        "Command line tool\n\n"~
        "Available commands:\n"~
        "  csa           Generate a CSA\n"~
        "  sync-id       Synchronize the ID\n\n"~
        "Optional arguments:\n"~
        "  -h, --help    Show this help message and exit\n\n"~
        "Error: Subcommand is required: csa, sync-id\n");
    }
    {
        static string captured;

        enum Config config = {
            requireSubCommand: true,
            helpOnError: Config.HelpOnError.usage,
            styling: Style.None,
            stylingMode: Config.StylingMode.off,
            helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
            errorHandler: (msg) { captured ~= "Error: " ~ msg ~ "\n"; },
        };

        T t;
        assert(CLI!(config, T).parseArgs(t, []).isError("Subcommand is required","csa","sync-id"));
        assert(captured == "Usage: my-app-name [-h] <command> [<args>]\n"~
        "Error: Subcommand is required: csa, sync-id\n");
    }
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

unittest
{
    struct T
    {
        struct cmd1
        {
            string foo;
            string bar;
            string baz;
        }
        struct cmd2
        {
            string cat,can,dog;
        }

        @NamedArgument("apple","a")
        string a = "dummyA";
        @NamedArgument
        string s = "dummyS";
        @NamedArgument
        string b = "dummyB";

        @(NamedArgument.Hidden)
        string hidden;

        SubCommand!(cmd1, cmd2) cmd;
    }

    assert(CLI!T.completeArgs([]) == ["--apple","--help","-a","-b","-h","-s","cmd1","cmd2"]);
    assert(CLI!T.completeArgs([""]) == ["--apple","--help","-a","-b","-h","-s","cmd1","cmd2"]);
    assert(CLI!T.completeArgs(["-a"]) == ["-a"]);
    assert(CLI!T.completeArgs(["c"]) == ["cmd1","cmd2"]);
    assert(CLI!T.completeArgs(["cmd1"]) == ["cmd1"]);
    // cmd1 has no subcommands of its own, and T's cmd1/cmd2 are no longer offered once a
    // subcommand is selected (they would be rejected if typed, per `fix(parser): Don't let
    // parent subcommands replace the selected one`).
    assert(CLI!T.completeArgs(["cmd1",""]) == ["--apple","--bar","--baz","--foo","--help","-a","-b","-h","-s"]);
    assert(CLI!T.completeArgs(["-a","val-a",""]) == ["--apple","--help","-a","-b","-h","-s","cmd1","cmd2"]);

    assert(!CLI!T.complete(["init","--bash","--commandName","mytool"]));
    assert(!CLI!T.complete(["init","--zsh"]));
    assert(!CLI!T.complete(["init","--tcsh"]));
    assert(!CLI!T.complete(["init","--fish"]));

    assert(CLI!T.complete(["init","--unknown"]));

    import std.process: environment;
    {
        environment["COMP_LINE"] = "mytool ";
        assert(!CLI!T.complete(["--bash","--","---","foo","foo"]));

        environment["COMP_LINE"] = "mytool c";
        assert(!CLI!T.complete(["--bash","--","c","---"]));

        environment.remove("COMP_LINE");
    }
    assert(!CLI!T.complete(["--zsh","--",""]));
    assert(!CLI!T.complete(["--zsh","--","c"]));
    {
        environment["COMMAND_LINE"] = "mytool ";
        assert(!CLI!T.complete(["--tcsh","--"]));

        environment["COMMAND_LINE"] = "mytool c";
        assert(!CLI!T.complete(["--fish","--","c"]));

        environment.remove("COMMAND_LINE");
    }
}

unittest
{
    import std.algorithm: filter, startsWith;
    import std.conv: to;

    // Completion must suggest only those subcommands that the parser accepts at that position
    void checkSuggestedSubCommands(T)(string[] args)
    {
        foreach(name; CLI!T.completeArgs(args ~ "").filter!(_ => !_.startsWith("-")))
        {
            T t;
            string[] unrecognizedArgs;
            assert(CLI!T.parseKnownArgs(t, args ~ name, unrecognizedArgs));
            assert(unrecognizedArgs.length == 0, "Suggested subcommand is not accepted: "~(args ~ name).to!string);
        }
    }

    struct T
    {
        struct sub1 {}
        struct sub2 {}
        struct cmd1
        {
            string foo;
            SubCommand!(sub1, sub2) sub;
        }
        struct cmd2 {}

        SubCommand!(cmd1, cmd2) cmd;
    }

    checkSuggestedSubCommands!T([]);
    checkSuggestedSubCommands!T(["cmd1"]);
    checkSuggestedSubCommands!T(["cmd1","sub1"]);

    struct D
    {
        struct cmd1 { string foo; }
        struct cmd2 {}

        SubCommand!(Default!cmd1, cmd2) cmd;
    }

    checkSuggestedSubCommands!D([]);
    checkSuggestedSubCommands!D(["--foo","FOO"]);
    checkSuggestedSubCommands!D(["cmd1"]);
}

unittest
{
    struct T
    {
        struct cmd1 {}
        @(Command("Cmd2")) struct cmd2 {}

        SubCommand!(cmd1, cmd2) cmd;
    }

    enum Config config = { caseSensitiveSubCommand: false };

    // The parser accepts subcommands in any case...
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, ["CMD1"]));
        assert(CLI!(config, T).parseArgs(t, ["cmd2"]));
    }

    // Names are suggested as they are declared when nothing is typed yet...
    assert(CLI!(config, T).completeArgs([""]) == ["--help","-h","Cmd2","cmd1"]);

    // ...otherwise a prefix in any case completes to what was typed followed by the rest of the declared name,
    // so that shells that filter suggestions by the typed word (zsh, tcsh, fish) keep all of them
    assert(CLI!(config, T).completeArgs(["c"])    == ["cmd1","cmd2"]);
    assert(CLI!(config, T).completeArgs(["C"])    == ["Cmd1","Cmd2"]);
    assert(CLI!(config, T).completeArgs(["CMD"])  == ["CMD1","CMD2"]);
    assert(CLI!(config, T).completeArgs(["cMd1"]) == ["cMd1"]);
}

unittest
{
    // Subcommand names with letters whose upper-case form has a different length in UTF-8
    struct T
    {
        @(Command("ⱥcmd"))   struct cmd1 {}
        @(Command("ſtart"))  struct cmd2 {}
        @(Command("straße")) struct cmd3 {}

        SubCommand!(cmd1, cmd2, cmd3) cmd;
    }

    enum Config config = { caseSensitiveSubCommand: false };

    // Prefixes are matched the same way the parser matches names
    assert(CLI!(config, T).completeArgs(["Ⱥ"])      == ["Ⱥcmd"]);
    assert(CLI!(config, T).completeArgs(["S"])      == ["Start","Straße"]);
    assert(CLI!(config, T).completeArgs(["STRASS"]) == ["STRASSe"]);
    // "STRAS" ends in the middle of "SS" (upper-cased "ß"), so the declared name is suggested
    assert(CLI!(config, T).completeArgs(["STRAS"])  == ["straße"]);

    // The parser accepts all of the suggestions
    foreach(arg; ["Ⱥcmd","Start","Straße","STRASSe","straße"])
    {
        T t;
        assert(CLI!(config, T).parseArgs(t, [arg]), arg);
    }
}

unittest
{
    struct T
    {
        @(NamedArgument.NumberOfValues(1,3))
        int[] a;
        @(NamedArgument.NumberOfValues(2))
        int[] b;
    }

    auto test(string[] args)
    {
        enum Config config = { variadicNamedArgument: true };

        T t;
        assert(CLI!(config, T).parseArgs(t, args));
        return t;
    }


    assert(test(["-a","1","2","3","-b","4","5"]) == T([1,2,3],[4,5]));
    assert(test(["-a","1","-b","4","5"]) == T([1],[4,5]));
}

unittest
{
    struct T
    {
        @NamedArgument string[] a;
        @PositionalArgument string[]  b;
    }

    auto test(string[] args)
    {
        T t;
        assert(CLI!T.parseArgs(t, args));
        return t;
    }

    assert(test(["-a","a","b1","b2"]) == T(["a"],["b1","b2"]));
    assert(test(["-a","a","b1","b2", "-a", "a2"]) == T(["a","a2"],["b1","b2"]));
}


unittest
{
    struct T
    {
        @(NamedArgument.Counter) int a;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-a","-a","-a"]));
    assert(t == T(3));
}


unittest
{
    struct T
    {
        @(NamedArgument.AllowedValues(1,3,5)) int a;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-a", "3"]));
    assert(t == T(3));
    assert(CLI!T.parseArgs(t, ["-a", "2"]).isError("Invalid value","2"));
}

unittest
{
    struct T
    {
        @(PositionalArgument.AllowedValues(1,3,5)) int a;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["3"]));
    assert(t == T(3));
    assert(CLI!T.parseArgs(t, ["2"]).isError("Invalid value","2"));
}

unittest
{
    struct T
    {
        @(NamedArgument.AllowedValues("apple","pear","banana"))
        string fruit;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["--fruit", "apple"]));
    assert(t == T("apple"));
    assert(CLI!T.parseArgs(t, ["--fruit", "kiwi"]).isError("Invalid value","kiwi"));
}

unittest
{
    struct T
    {
        @NamedArgument
        string a;
        @NamedArgument
        string b;

        @PositionalArgument
        string[] args;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-a","A","--","-b","B"]));
    assert(t == T("A","",["-b","B"]));
}

unittest
{
    struct T
    {
        @NamedArgument int i;
        @NamedArgument(["u","u1"])  uint u;
        @NamedArgument("d","d1")  double d;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-i","-5","-u","8","-d","12.345"]));
    assert(t == T(-5,8,12.345));
    assert(CLI!T.parseArgs(t, ["-i","-5","--u1","8","--d1","12.345"]));
    assert(t == T(-5,8,12.345));
}

unittest
{
    struct T
    {
        enum Fruit {
            apple,
            @AllowedValues("no-apple","noapple")
            noapple
        };

        Fruit a;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-a","apple"]));
    assert(t == T(T.Fruit.apple));
    assert(CLI!T.parseArgs(t, ["-a=no-apple"]));
    assert(t == T(T.Fruit.noapple));
    assert(CLI!T.parseArgs(t, ["-a","noapple"]));
    assert(t == T(T.Fruit.noapple));
}

unittest
{
    struct T
    {
        @(NamedArgument.AllowNoValue(10)) int a;
        @(NamedArgument.ForceNoValue(20)) int b;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-a"]));
    assert(t.a == 10);
    assert(CLI!T.parseArgs(t, ["-b"]));
    assert(t.b == 20);
    assert(CLI!T.parseArgs(t, ["-a", "30"]));
    assert(t.a == 30);
    assert(CLI!T.parseArgs(t, ["-b","30"]).isError("Unrecognized arguments","30"));
}

unittest
{
    struct T
    {
        @(NamedArgument
         .PreValidation((string s) { return s.length > 1 && s[0] == '!'; })
         .Parse        ((string s) { return cast(char) s[1]; })
         .Validation   ((char v) { return v >= '0' && v <= '9'; })
         .Action       ((ref int a, char v) { a = v - '0'; })
        )
        int a;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-a","!4"]));
    assert(t == T(4));
}

unittest
{
    static struct T
    {
        int a;

        @(NamedArgument("a")) void foo() { a++; }
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-a","-a","-a","-a"]));
    assert(t == T(4));
}

unittest
{
    static struct T
    {
        @NamedArgument("f", "foo")
        bool f;

        @NamedArgument("b", "bar")
        void b(bool val) { b_val = val; b_used = true; }
        bool b_val;
        bool b_used;
    }

    auto test(string[] args)
    {
        T t;
        assert(CLI!T.parseArgs(t, args));
        return t;
    }

    assert(test(["-f"])       == T(true));
    assert(test(["--foo"])    == T(true));
    assert(test(["--no-foo"]) == T(false));
    assert(test(["-b"])       == T(false, true, true));
    assert(test(["--bar"])    == T(false, true, true));
    assert(test(["--no-bar"]) == T(false, false, true));
}

unittest
{
    struct Value { string a; }
    struct T
    {
        @(NamedArgument.Parse((string _) => Value(_)))
        Value s;
    }

    T t;
    assert(CLI!T.parseArgs(t, ["-s","foo"]));
    assert(t == T(Value("foo")));
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

unittest
{
    struct T
    {
        @(NamedArgument.Required)  string s;
    }
    T t;
    assert(CLI!T.parseArgs(t, []).isError("The following argument is required","-s"));
}

// All missed required arguments are listed in one error message, along with their help text
// https://github.com/andrey-zherikov/argparse/issues/195
unittest
{
    struct T
    {
        @(NamedArgument.Required.Description("File to read"))
        string input;

        @(NamedArgument.Required.Description("Where to write"))
        string output;

        @(PositionalArgument(0, "dest").Description("Upload target"))
        string destination;
    }

    T t;
    auto res = CLI!T.parseArgs(t, []);

    assert(res.errorMessages.length == 1);
    assert(res.isError("The following arguments are required",
                       "--input" , "File to read",
                       "--output", "Where to write",
                       "dest"    , "Upload target"));
}

// Missed required arguments do not hide the restrictions that are violated at the same time
unittest
{
    struct T
    {
        @(NamedArgument.Required)  string req;

        // note: once any member has an argument UDA, only annotated members are arguments
        @MutuallyExclusive()
        {
            @NamedArgument string a;
            @NamedArgument string b;
        }
    }

    T t;
    auto res = CLI!T.parseArgs(t, ["-a","a","-b","b"]);

    assert(res.errorMessages.length == 2);
    assert(res.isError("The following argument is required","--req"));
    assert(res.isError("Argument","-a","is not allowed with argument","-b"));
}

unittest
{
    // All missed required arguments are reported together with violated restriction, each error goes to errorHandler
    struct T
    {
        @(NamedArgument.Required.Description("File to read the data from"))
        string input;

        @(PositionalArgument(0).Description("Where to upload the result"))
        string destination;

        @MutuallyExclusive()
        {
            @(NamedArgument.Description("Print more details"))
            bool verbose;

            @(NamedArgument.Description("Print nothing"))
            bool quiet;
        }
    }

    static string[] captured;

    enum Config config = {
        styling: Style.None,
        stylingMode: Config.StylingMode.off,
        errorHandler: (msg) { captured ~= msg; },
    };

    T t;
    assert(CLI!(config, T).parseArgs(t, ["--verbose","--quiet"]).isError);
    assert(captured == [
        "The following arguments are required:\n"~
        "  --input INPUT    File to read the data from\n"~
        "  destination      Where to upload the result",
        "Argument '--verbose' is not allowed with argument '--quiet'",
    ]);
}

unittest
{
    struct T
    {
        @MutuallyExclusive()
        {
            string a;
            string b;
        }
    }

    T t;

    // Either or no argument is allowed
    assert(CLI!T.parseArgs(t, ["-a","a"]));
    assert(CLI!T.parseArgs(t, ["-b","b"]));
    assert(CLI!T.parseArgs(t, []));

    // Both arguments are not allowed
    assert(CLI!T.parseArgs(t, ["-a","a","-b","b"]).isError("Argument","-a","is not allowed with argument","-b"));
}

unittest
{
    struct T
    {
        @(MutuallyExclusive.Required)
        {
            string a;
            string b;
        }
    }

    T t;

    // Either argument is allowed
    assert(CLI!T.parseArgs(t, ["-a","a"]));
    assert(CLI!T.parseArgs(t, ["-b","b"]));

    // Both arguments or no argument is not allowed
    assert(CLI!T.parseArgs(t, []).isError("One of the following arguments is required","-a","-b"));
    assert(CLI!T.parseArgs(t, ["-a","a","-b","b"]).isError("Argument","-a","is not allowed with argument","-b"));
}

unittest
{
    struct T
    {
        @RequiredTogether()
        {
            string a;
            string b;
        }
    }

    T t;

    // Both or no argument is allowed
    assert(CLI!T.parseArgs(t, ["-a","a","-b","b"]));
    assert(CLI!T.parseArgs(t, []));

    // Single argument is not allowed
    assert(CLI!T.parseArgs(t, ["-a","a"]).isError("Missed argument","-b","it is required by argument","-a"));
    assert(CLI!T.parseArgs(t, ["-b","b"]).isError("Missed argument","-a","it is required by argument","-b"));
}

unittest
{
    struct T
    {
        @(RequiredTogether.Required)
        {
            string a;
            string b;
        }
    }

    T t;

    // Both arguments are allowed
    assert(CLI!T.parseArgs(t, ["-a","a","-b","b"]));

    // Single argument or no argument is not allowed
    assert(CLI!T.parseArgs(t, ["-a","a"]).isError("Missed argument","-b","it is required by argument","-a"));
    assert(CLI!T.parseArgs(t, ["-b","b"]).isError("Missed argument","-a","it is required by argument","-b"));
    assert(CLI!T.parseArgs(t, []).isError("One of the following arguments is required","-a","-b"));
}


unittest
{
    struct SUB
    {
        @(NamedArgument.Required)
        string req_sub;
    }
    struct TOP
    {
        @(NamedArgument.Required)
        string req_top;

        SubCommand!SUB cmd;
    }

    auto test(string[] args)
    {
        TOP t;
        return CLI!TOP.parseArgs(t, args);
    }

    // Missing arguments of the whole command stack are reported together
    assert(test(["SUB"]).isError("The following arguments are required","--req_top","--req_sub"));
    assert(test(["SUB","--req_sub","v"]).isError("The following argument is required","--req_top"));
    assert(test(["SUB","--req_top","v"]).isError("The following argument is required","--req_sub"));
    assert(test(["SUB","--req_sub","v","--req_top","v"]));
}


///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

unittest
{
    static auto epilog() { return "custom epilog"; }
    @(Command("MYPROG")
     .Description("custom description")
     .Epilog(epilog)
    )
    struct T
    {
        @NamedArgument  string s;
        @(NamedArgument.Placeholder("VALUE"))  string p;

        @(NamedArgument.Hidden)  string hidden;

        enum Fruit { apple, pear };
        @(NamedArgument(["f","fruit"]).Required.Description("This is a help text for fruit. Very very very very very very very very very very very very very very very very very very very long text")) Fruit f;

        @(NamedArgument.AllowedValues(1,4,16,8)) int i;

        @(PositionalArgument(0, "param0").Description("This is a help text for param0. Very very very very very very very very very very very very very very very very very very very long text")) string _param0;
        @(PositionalArgument(1).AllowedValues("q","a")) string param1;
    }

    static string captured;

    enum Config config = {
        styling: Style.None,
        helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
    };

    T t;
    assert(CLI!(config, T).parseArgs(t, ["-h"]).isHelpWanted);
    assert(captured == "Usage: MYPROG [-s S] [-p VALUE] -f {apple,pear} [-i {1,4,16,8}] [-h] param0 {q,a}\n\n"~
        "custom description\n\n"~
        "Required arguments:\n"~
        "  -f {apple,pear}, --fruit {apple,pear}\n"~
        "                   This is a help text for fruit. Very very very very very very\n"~
        "                   very very very very very very very very very very very very\n"~
        "                   very long text\n"~
        "  param0           This is a help text for param0. Very very very very very very\n"~
        "                   very very very very very very very very very very very very\n"~
        "                   very long text\n"~
        "  {q,a}\n\n"~
        "Optional arguments:\n"~
        "  -s S\n"~
        "  -p VALUE\n"~
        "  -i {1,4,16,8}\n"~
        "  -h, --help       Show this help message and exit\n\n"~
        "custom epilog\n");
}

unittest
{
    @(Command("MYPROG"))
    struct T
    {
        @(ArgumentGroup("group1").Description("group1 description"))
        {
            @NamedArgument
            {
                string a;
                string b;
            }
            @PositionalArgument string p;
        }

        @(ArgumentGroup("group2").Description("group2 description"))
        @NamedArgument
        {
            string c;
            string d;
        }
        @PositionalArgument string q;
    }

    static string captured;

    enum Config config = {
        styling: Style.None,
        helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
    };

    T t;
    assert(CLI!(config, T).parseArgs(t, ["-h"]).isHelpWanted);
    assert(captured == "Usage: MYPROG [-a A] [-b B] [-c C] [-d D] [-h] p q\n\n"~
        "group1:\n"~
        "  group1 description\n\n"~
        "  -a A\n"~
        "  -b B\n"~
        "  p\n\n"~
        "group2:\n"~
        "  group2 description\n\n"~
        "  -c C\n"~
        "  -d D\n\n"~
        "Required arguments:\n"~
        "  q\n\n"~
        "Optional arguments:\n"~
        "  -h, --help    Show this help message and exit\n\n");
}

unittest
{
    @(Command("MYPROG"))
    struct T
    {
        @(Command.ShortDescription("Perform cmd 1"))
        struct cmd1
        {
            string a;
        }
        @(Command("very-long-command-name-2").ShortDescription("Perform cmd 2"))
        struct CMD2
        {
            string b;
        }

        string c;
        string d;

        SubCommand!(cmd1, CMD2) cmd;
    }

    {
        static string captured;

        enum Config config = {
            styling: Style.None,
            helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
        };

        T t;
        assert(CLI!(config, T).parseArgs(t, ["-h"]).isHelpWanted);
        assert(captured == "Usage: MYPROG [-c C] [-d D] [-h] <command> [<args>]\n\n"~
        "Available commands:\n"~
        "  cmd1          Perform cmd 1\n"~
        "  very-long-command-name-2\n"~
        "                Perform cmd 2\n\n"~
        "Optional arguments:\n"~
        "  -c C\n"~
        "  -d D\n"~
        "  -h, --help    Show this help message and exit\n\n");
    }
    {
        static string captured;

        enum Config config = {
            styling: Style.None,
            helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
        };

        T t;
        assert(CLI!(config, T).parseArgs(t, ["cmd1", "-h"]).isHelpWanted);
        assert(captured == "Usage: MYPROG cmd1 [-a A] [-h]\n\n"~
        "Optional arguments:\n"~
        "  -a A\n"~
        "  -h, --help    Show this help message and exit\n"~
        "  -c C\n"~
        "  -d D\n\n");
    }
}

unittest
{
    @(Command("MYPROG"))
    struct T
    {
        struct cmd1
        {
        }
        @(Command.ShortDescription("Perform cmd 2"))
        struct cmd2
        {
        }

        string c;

        SubCommand!(Default!cmd1, cmd2) cmd;
    }

    static string captured;

    enum Config config = {
        styling: Style.None,
        helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
    };

    T t;
    assert(CLI!(config, T).parseArgs(t, ["-h"]).isHelpWanted);
    assert(captured == "Usage: MYPROG [-c C] [-h] <command> [<args>]\n\n"~
    "Available commands:\n"~
    "  cmd1 (default)\n"~
    "  cmd2              Perform cmd 2\n\n"~
    "Optional arguments:\n"~
    "  -c C\n"~
    "  -h, --help        Show this help message and exit\n\n");
}

unittest
{
    @(Command("MYPROG"))
    struct T
    {
        @NamedArgument("f","foo")
        bool foo;

        @NamedArgument("b","bar")
        void bar(bool value) {}
    }

    static string captured;

    enum Config config = {
        styling: Style.None,
        helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
    };

    T t;
    assert(CLI!(config, T).parseArgs(t, ["cmd1", "-h"]).isHelpWanted);
    assert(captured == "Usage: MYPROG [-f] [-b] [-h]\n\n"~
    "Optional arguments:\n"~
    "  -f, --[no-]foo\n"~
    "  -b, --[no-]bar\n"~
    "  -h, --help        Show this help message and exit\n\n");
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// https://github.com/andrey-zherikov/argparse/issues/148
unittest
{
    import std.typecons: Nullable;

    @(Command("MYPROG"))
    struct T
    {
        enum Mode { WALK, RUN }

        @(NamedArgument.Description("desc for a"))      string a = "abc";
        @NamedArgument                                  string b;
        @NamedArgument                                  Mode mode;
        @(NamedArgument.Required)                       Mode req;
        @(NamedArgument.PrintDefaultValueInHelp(false)) Mode quiet;
        @(NamedArgument.PrintDefaultValueInHelp)        string forced;
        @(NamedArgument.PrintDefaultValueInHelp(() => Nullable!string("number of CPUs"))) int j;
        @(NamedArgument.PrintDefaultValueInHelp(() => Nullable!string.init))              string k = "abc";
        @NamedArgument                                  string[] arr = ["x","y"];
        @NamedArgument                                  int[string] aa = ["a":1];
        @(PositionalArgument(0).Optional)               string pos = "xyz";
    }

    static string captured;

    enum Config config = {
        styling: Style.None,
        helpPrinterFactory: (config, style, sink) => new DefaultHelpPrinter(config, style, (_) { captured ~= _; }),
    };

    T t;
    assert(CLI!(config, T).parseArgs(t, ["-h"]).isHelpWanted);
    assert(captured == "Usage: MYPROG [-a A] [-b B] [--mode {WALK,RUN}] --req {WALK,RUN} [--quiet {WALK,RUN}]"~
    " [--forced FORCED] [-j J] [-k K] [--arr ARR ...] [--aa AA ...] [-h] [pos]\n\n"~
    "Required arguments:\n"~
    "  --req {WALK,RUN}\n\n"~
    "Optional arguments:\n"~
    "  -a A                  desc for a (default: abc)\n"~   // initialized with non-init value
    "  -b B\n"~                                              // no initializer
    "  --mode {WALK,RUN}     (default: WALK)\n"~             // enum
    "  --quiet {WALK,RUN}\n"~                                // enum but explicitly disabled
    "  --forced FORCED       (default: )\n"~                 // no initializer but explicitly enabled
    "  -j J                  (default: number of CPUs)\n"~   // provided by a function
    "  -k K\n"~                                              // suppressed by a function
    "  --arr ARR ...         (default: x,y)\n"~
    "  --aa AA ...           (default: a=1)\n"~
    "  [pos]                 (default: xyz)\n"~
    "  -h, --help            Show this help message and exit\n\n");
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// https://github.com/andrey-zherikov/argparse/issues/231
unittest {
    import std.process : environment;

    // Test an optional named argument
    @(Command("Program1"))
    struct Program1
    {
        @(NamedArgument(`user`).EnvFallback(`ARGPARSE_USERNAME`))
        string username;
    }

    Program1 p1;
    assert(CLI!Program1.parseArgs(p1, []));
    assert(p1.username is null);
    environment[`ARGPARSE_USERNAME`] = "John F. Doe";
    assert(CLI!Program1.parseArgs(p1, []));
    assert(p1.username == "John F. Doe");
    p1 = Program1.init;
    assert(CLI!Program1.parseArgs(p1, [`--user`, `Billy Joel`]));
    assert(p1.username == "Billy Joel");
    version (none) {
        // Uncomment after fixing:
        // https://github.com/andrey-zherikov/argparse/issues/219
        environment[`ARGPARSE_USERNAME`] = "";
        assert(CLI!Program1.parseArgs(p1, []));
        assert(p1.username !is null);
    }
    environment.remove(`ARGPARSE_USERNAME`);

    // Test a required Positional Argument
    @(Command("Program2"))
    struct Program2
    {
        @(PositionalArgument().EnvFallback(`ARGPARSE_REQUIRED_USERNAME`))
        string username;
    }
    Program2 p2;
    assert(!CLI!Program2.parseArgs(p2, []));
    assert(p2.username is null);
    environment[`ARGPARSE_REQUIRED_USERNAME`] = "RequiredUsername";
    assert(CLI!Program2.parseArgs(p2, []));
    assert(p2.username == "RequiredUsername");
    assert(CLI!Program2.parseArgs(p2, ["CLIUsername"]));
    assert(p2.username == "CLIUsername");
    environment.remove(`ARGPARSE_REQUIRED_USERNAME`);
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// https://github.com/andrey-zherikov/argparse/issues/243
unittest
{
    import std.process : environment;
    struct Program {
        struct check {
        }

        struct serve {
            @(NamedArgument.EnvFallback("__NAME__"))
            string name = "default";

            @(NamedArgument.Required.EnvFallback("__PWD__"))
            string pwd;

            @(NamedArgument.Required)
            string url;
        }

        SubCommand!(check, Default!serve) cmd;
    }

    {
        Program p;
        // Neither the environment variable nor the command line provides `pwd`, and `url` is missing too
        assert(CLI!Program.parseArgs(p, [])       .isError("The following arguments are required","pwd","url"));
        assert(CLI!Program.parseArgs(p, ["serve"]).isError("The following arguments are required","pwd","url"));
    }
    {
        environment["__PWD__"] = "foo";
        scope(exit) environment.remove("__PWD__");

        Program p;
        assert(CLI!Program.parseArgs(p, [])       .isError("The following argument is required","url"));
        assert(CLI!Program.parseArgs(p, ["serve"]).isError("The following argument is required","url"));

        assert(CLI!Program.parseArgs(p, ["--url","url1"]));
        assert(p == Program(typeof(Program.cmd)(Program.serve(pwd: "foo", url:"url1"))));

        assert(CLI!Program.parseArgs(p, ["serve","--url","url2"]));
        assert(p == Program(typeof(Program.cmd)(Program.serve(pwd: "foo", url:"url2"))));
    }
}