module argparse.internal.completer;

import argparse.config;
import argparse.result;
import argparse.api.argument: NamedArgument, PositionalArgument, Description, Optional;
import argparse.api.command: Command, Description, ShortDescription;
import argparse.api.restriction: MutuallyExclusive;
import argparse.api.subcommand: SubCommand, Default;
import argparse.internal.command: Suggestion;
import argparse.internal.commandinfo: CommandInfo;
import argparse.internal.commandstack;
import argparse.internal.tokenizer: Tokenizer, SubCommandToken = SubCommand;

import std.traits: getUDAs;


///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

private string defaultCommandName(COMMAND)()
{
    static if(getUDAs!(COMMAND, CommandInfo).length > 0 || getUDAs!(COMMAND, Command).length > 0)
    {
        static if(getUDAs!(COMMAND, CommandInfo).length > 0)
            enum names = getUDAs!(COMMAND, CommandInfo)[0].names;
        else
            enum names = CommandInfo.init.names;

        static if(names.length > 0 && names[0] != "")
            return names[0];
        else
        {
            import core.runtime: Runtime;
            import std.path: baseName;
            return Runtime.args[0].baseName;
        }
    }
    else
        return COMMAND.stringof;
}

unittest
{
    import core.runtime: Runtime;
    import std.path: baseName;

    @Command
    struct T {}

    assert(defaultCommandName!T == Runtime.args[0].baseName);
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

@(Command("complete")
.Description("Print completion.")
)
private struct CompleteCmd
{
    @MutuallyExclusive
    {
        @(NamedArgument.Description("Provide completion for bash."))
        bool bash;
        @(NamedArgument.Description("Provide completion for zsh."))
        bool zsh;
        @(NamedArgument.Description("Provide completion for tcsh."))
        bool tcsh;
        @(NamedArgument.Description("Provide completion for fish."))
        bool fish;
    }

    @(PositionalArgument(0).Optional)
    string[] args;

    void execute(Config config, COMMAND)()
    {
        import std.process: environment;
        import std.stdio: writeln;
        import std.algorithm: each;

        if(zsh)
        {
            // zsh passes the words to complete as-is, and is able to present the suggestions
            foreach(suggestion; suggestArgs!(config, COMMAND)(args))
                writeln(suggestion.toTabSeparated);
            return;
        }

        if(bash)
        {
            // According to bash documentation:
            //   When the function or command is invoked, the first argument ($1) is the name of the command whose
            //   arguments are being completed, the second` argument ($2) is the word being completed, and the third
            //   argument ($3) is the word preceding the word being completed on the current command line.
            //
            // We don't use these arguments so we just remove those after "---" including itself
            while(args.length > 0 && args[$-1] != "---")
                args = args[0..$-1];

            // Remove "---"
            if(args.length > 0 && args[$-1] == "---")
                args = args[0..$-1];

            // COMP_LINE environment variable contains current command line so if it ends with space ' ' then we
            // should provide all available arguments. To do so, we add an empty argument
            auto cmdLine = environment.get("COMP_LINE", "");
            if(cmdLine.length > 0 && cmdLine[$-1] == ' ')
                args ~= "";
        }
        else if(tcsh || fish)
        {
            // COMMAND_LINE environment variable contains current command line so if it ends with space ' ' then we
            // should provide all available arguments. To do so, we add an empty argument
            auto cmdLine = environment.get("COMMAND_LINE", "");
            if(cmdLine.length > 0 && cmdLine[$-1] == ' ')
                args ~= "";
        }

        completeArgs!(config, COMMAND)(args).each!writeln;
    }
}

/**
 * Returns: `suggestion` as a line of the output for shells that present descriptions, i.e.
 * `<kind>\t<name>\t<description>`, where `<kind>` is either `command` or `option`. Characters that would break that
 * format are replaced by spaces in the description.
 */
private string toTabSeparated(Suggestion suggestion)
{
    import std.string: tr;

    return (suggestion.kind == Suggestion.Kind.subCommand ? "command" : "option") ~ "\t" ~
        suggestion.name ~ "\t" ~ suggestion.description.tr("\t\r\n", "   ");
}

unittest
{
    assert(Suggestion(Suggestion.Kind.subCommand, "cmd", "Do things.").toTabSeparated == "command\tcmd\tDo things.");
    assert(Suggestion(Suggestion.Kind.argument, "--foo", "").toTabSeparated == "option\t--foo\t");
    assert(Suggestion(Suggestion.Kind.argument, "--foo", "Multi\nline\twith tab").toTabSeparated ==
        "option\t--foo\tMulti line with tab");
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package(argparse) struct Complete(COMMAND)
{
    @(Command("init")
    .Description("Print initialization script for shell completion.")
    .ShortDescription("Print initialization script.")
    )
    private struct InitCmd
    {
        @MutuallyExclusive
        {
            @(NamedArgument.Description("Provide completion for bash."))
            bool bash;
            @(NamedArgument.Description("Provide completion for zsh."))
            bool zsh;
            @(NamedArgument.Description("Provide completion for tcsh."))
            bool tcsh;
            @(NamedArgument.Description("Provide completion for fish."))
            bool fish;
        }

        @(NamedArgument.Description("Path to completer. Default value: path to this executable."))
        string completerPath; // path to this binary

        @(NamedArgument.Description("Command name. Default value: "~defaultCommandName!COMMAND~"."))
        string commandName;   // command to complete

        void execute(Config config, COMMAND)()
        {
            import std.stdio: writeln;

            if(completerPath.length == 0)
            {
                import std.file: thisExePath;
                completerPath = thisExePath();
            }

            string commandNameArg;
            if(commandName == "")
                commandName = defaultCommandName!COMMAND;
            else if(commandName != defaultCommandName!COMMAND)
                commandNameArg = " --commandName "~commandName;

            if(bash)
            {
                // According to bash documentation:
                //   When the function or command is invoked, the first argument ($1) is the name of the command whose
                //   arguments are being completed, the second` argument ($2) is the word being completed, and the third
                //   argument ($3) is the word preceding the word being completed on the current command line.
                //
                // So we add "---" argument to distinguish between the end of actual parameters and those that were added by bash

                writeln("# Add this source command into .bashrc:");
                writeln("#       source <(", completerPath, " init --bash", commandNameArg, ")");
                // 'eval' is used to properly get arguments with spaces. For example, in case of "1 2" argument,
                // we will get "1 2" as is, compare to "\"1", "2\"" without 'eval'.
                writeln("complete -C 'eval ", completerPath, " --bash -- $COMP_LINE ---' ", commandName);
            }
            else if(zsh)
            {
                // The output is a native completion function that works both when sourced and when autoloaded
                // from `$fpath`. In the latter case, zsh uses the content of the file as the body of the function
                // named after the file, so the function is defined again and has to be called on first use.
                // The first word is the command name, which `completeArgs` doesn't expect.
                const func = "_" ~ commandName;
                writeln("#compdef ", commandName);
                writeln("# Either save this output as '", func, "' in a directory listed in $fpath,");
                writeln("# or add this source command after compinit into your .zshrc:");
                writeln("#       source <(", completerPath, " init --zsh", commandNameArg, ")");
                writeln("compdef ", func, " ", commandName);
                // Arrays aren't named `commands` and `options` as those are special parameters in zsh
                writeln(func, "() {");
                writeln("    local -a cmds opts");
                writeln("    local kind name description");
                writeln(`    while IFS=$'\t' read -r kind name description; do`);
                writeln(`        # _describe separates names from descriptions with ':'`);
                writeln(`        name=${name//:/\\:}`);
                writeln(`        case $kind in`);
                writeln(`            command) cmds+=("$name${description:+:$description}") ;;`);
                writeln(`            option) opts+=("$name${description:+:$description}") ;;`);
                writeln(`        esac`);
                writeln(`    done < <(`, completerPath, ` --zsh -- "${(@Q)words[2,CURRENT]}" 2>/dev/null)`);
                writeln(`    # Like git, suggest options only when there is no command to suggest, e.g. once '-' is typed.`);
                writeln(`    # -O lifts the need for a '-' prefix, otherwise options of a command without subcommands`);
                writeln(`    # would never be suggested, as there is nothing else to complete.`);
                writeln(`    if (( $#cmds )); then`);
                writeln(`        _describe -t commands command cmds`);
                writeln(`    else`);
                writeln(`        _describe -O option opts`);
                writeln(`    fi`);
                writeln("}");
                writeln(`if [ "$funcstack[1]" = "`, func, `" ]; then`);
                writeln(`    `, func, ` "$@"`);
                writeln("fi");
            }
            else if(tcsh)
                {
                    // Comments start with ":" in tsch
                    writeln(": Add this eval command into .tcshrc:   ;");
                    writeln(":       eval `", completerPath, " init --tcsh", commandNameArg, "`     ;");
                    writeln("complete ", commandName, " 'p,*,`", completerPath, " --tcsh -- $COMMAND_LINE`,'");
                }
                else if(fish)
                    {
                        writeln("# Add this source command into ~/.config/fish/config.fish:");
                        writeln("#       ", completerPath, " init --fish", commandNameArg, " | source");
                        writeln("complete -c ", commandName, " -a '(COMMAND_LINE=(commandline -p) ", completerPath, " --fish -- (commandline -op))' --no-files");
                    }
        }
    }

    SubCommand!(InitCmd, Default!CompleteCmd) cmd;
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package(argparse) string[] completeArgs(Config config, COMMAND)(string[] args)
{
    import std.algorithm: map;
    import std.array: array;

    return suggestArgs!(config, COMMAND)(args).map!(_ => _.name).array;
}

private Suggestion[] suggestArgs(Config config, COMMAND)(string[] args)
{
    COMMAND dummy;
    auto cmdStack = createCommandStack!config(dummy);

    // if command line is empty then provide all suggestions
    if(args.length == 0)
        return cmdStack.getSuggestions("");

    // Ignore last argument while processing command line
    foreach(entry; Tokenizer(config, args[0..$-1], &cmdStack))
    {
        import std.sumtype: match;

        // Process subcommands only and ignore everything else
        entry.match!(
                (ref SubCommandToken c) { cmdStack.addCommand(c.cmdInit()); },
                (ref _) {}
            );
    }

    // Provide suggestions for the last argument only
    return cmdStack.getSuggestions(args[$-1]);
}

