module argparse.internal.commandstack;

import argparse.config;
import argparse.helpinfo: CommandHelpInfo;
import argparse.result;
import argparse.internal.arguments: ArgumentInfo;
import argparse.internal.command;
import argparse.internal.commandinfo: getTopLevelCommandInfo;
import argparse.internal.helpargument: getProgramName;
import argparse.internal.restriction: missingRequiredArgumentsError;

import std.range: back, popBack;


///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package struct FindResult
{
    Command.Argument arg;

    Command[] cmdStack;
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package struct CommandStack
{
    Command[] stack;

    size_t idxCurPositionalCmd;

    private this(Command cmd)
    {
        stack = [cmd];
    }

    void addCommand(Command cmd)
    {
        stack ~= cmd;
    }

    Suggestion[] getSuggestions(string arg) const
    {
        import std.algorithm: map, sort, uniq;
        import std.array: array;
        import std.range: join;

        // Named arguments can come from any command in the stack, as parent commands' arguments
        // can legitimately follow a subcommand.
        auto suggestions_ = stack.map!((ref _) => _.namedArgumentSuggestions(arg)).join;

        // Subcommands, however, can only come from the last command in the stack (plus the chain
        // of default subcommands reachable from it), consistent with `findSubCommand`.
        suggestions_ ~= stack.back.subCommandSuggestions(arg);
        for(auto newStack = stack[]; newStack.back.defaultSubCommand !is null;)
        {
            newStack ~= newStack.back.defaultSubCommand();
            suggestions_ ~= newStack.back.subCommandSuggestions(arg);
        }

        return suggestions_.sort!((a, b) => a.name < b.name).uniq!((a, b) => a.name == b.name).array;
    }

    CommandHelpInfo[] helpInfo() const
    {
        import std.algorithm: map;
        import std.array: array;

        auto res = stack.map!((ref _) => _.helpInfo).array;

        if(res[0].name.length == 0)
            res[0].name = getProgramName(); // set command name to executable name

        return res;
    }

    auto finalize(const Config config)
    {
        // Populate stack with default subcommands
        while(stack.back.defaultSubCommand)
            stack ~= stack.back.defaultSubCommand();

        auto restrictionErrors = Result.Success;

        foreach(ref cmd; stack)
            restrictionErrors ~= cmd.finalize(config, stack);

        // Required arguments are collected across the whole stack so that all of them are listed in
        // one message: a missing argument of a command must not hide a missing one of its subcommand.
        const(ArgumentInfo)[] missing;

        foreach(ref cmd; stack)
            missing ~= cmd.missingRequiredArguments();

        auto res = missing.length > 0 ? missingRequiredArgumentsError(config, missing) : Result.Success;

        res ~= restrictionErrors;

        return res;
    }

    auto findSubCommand(string name)
    {
        // Only the last subcommand is looked up
        if(auto res = stack.back.getSubCommand(name))
            return res;

        // Look up through default subcommands
        for(auto newStack = stack[]; newStack.back.defaultSubCommand !is null;)
        {
            newStack ~= newStack.back.defaultSubCommand();

            auto res = newStack.back.getSubCommand(name);
            if(res)
            {
                // update stack
                stack = newStack;

                return res;
            }
        }
        return null;
    }


    FindResult getNextPositionalArgument(bool lookInDefaultSubCommands)
    {
        // Look up in current command stack
        while(true)
        {
            auto res = stack[idxCurPositionalCmd].getNextPositionalArgument();
            if(res)
                return FindResult(res, stack[0..idxCurPositionalCmd+1]);

            if(idxCurPositionalCmd == stack.length-1)
                break;

            ++idxCurPositionalCmd;
        }

        if(lookInDefaultSubCommands)
        {
            for(auto newStack = stack[]; newStack.back.defaultSubCommand !is null;)
            {
                newStack ~= newStack.back.defaultSubCommand();

                auto res = newStack.back.getNextPositionalArgument();
                if(res)
                {
                    // update stack
                    stack = newStack;
                    idxCurPositionalCmd = stack.length-1;

                    return FindResult(res, newStack);
                }
            }
        }
        return FindResult.init;
    }


    private FindResult findNamedArgument(Command.Argument delegate(ref Command) find)
    {
        // Look up in command stack
        for(auto newStack = stack[]; newStack.length > 0; newStack.popBack)
        {
            auto res = find(newStack.back);
            if(res)
            return FindResult(res, newStack);
        }

        // Look up through default subcommands
        for(auto newStack = stack[]; newStack.back.defaultSubCommand !is null;)
        {
            newStack ~= newStack.back.defaultSubCommand();

            auto res = find(newStack.back);
            if(res)
            {
                // update stack
                stack = newStack;

                return FindResult(res, newStack);
            }
        }

        return FindResult.init;
    }

    FindResult findShortArgument(string name)
    {
        return findNamedArgument((ref cmd) => cmd.findShortNamedArgument(name));
    }

    FindResult findLongArgument(string name)
    {
        return findNamedArgument((ref cmd) => cmd.findLongNamedArgument(name));
    }
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package auto createCommandStack(Config config, COMMAND)(ref COMMAND receiver)
{
    return CommandStack(createCommand!config(receiver, getTopLevelCommandInfo!COMMAND(config)));
}
