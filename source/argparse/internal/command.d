module argparse.internal.command;

import argparse.config;
import argparse.helpinfo;
import argparse.param;
import argparse.result;
import argparse.style;
import argparse.api.subcommand;
import argparse.internal.arguments: Arguments, ArgumentInfo;
import argparse.internal.argumentudahelpers: getMemberArgumentUDA;
import argparse.internal.commandinfo;
import argparse.internal.helpargument;
import argparse.internal.restriction;
import argparse.internal.typetraits;

import std.algorithm: filter, map;
import std.array: array, join;
import std.meta;


///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

private struct SubCommands
{
    size_t[string] byName;

    CommandInfo[] info;


    void add(CommandInfo[] cmdInfo)
    {
        info = cmdInfo;

        foreach(index, info; cmdInfo)
            foreach(name; info.names)
            {
                assert(!(name in byName), "Duplicated name of subcommand: "~name);
                byName[name] = index;
            }
    }

    size_t find(string name) const
    {
        import std.uni: toUpper;

        auto pIndex = name in byName;
        if(pIndex)
            return *pIndex;

        pIndex = name.toUpper in byName;
        return (!pIndex || info[*pIndex].caseSensitive) ? size_t(-1) : *pIndex;
    }
}


///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

private Result ArgumentParsingFunction(alias uda, RECEIVER)(const Command[] cmdStack,
                                                            ref RECEIVER receiver,
                                                            ref RawParam param)
{
    static if(uda.info.memberSymbol)
        auto target = &__traits(getMember, receiver, uda.info.memberSymbol);
    else
        auto target = null;

    static if(is(typeof(target) == typeof(null)) || is(typeof(target) == function) || is(typeof(target) == delegate))
        return uda.parse(cmdStack, target, param);
    else
        return uda.parse(cmdStack, *target, param);
}

private Result ArgumentCompleteFunction(alias uda, RECEIVER)(const Command[] cmdStack,
                                                             ref RECEIVER receiver,
                                                             ref RawParam param)
{
    return Result.Success;
}


unittest
{
    struct T
    {
        void func() { throw new Exception("My Message."); }
    }

    T t;
    Config cfg;
    auto param = RawParam(&cfg, "func", []);

    enum uda = getMemberArgumentUDA!(T, "func")(Config.init);

    auto res = ArgumentParsingFunction!uda([], t, param);

    assert(res.isError("func",": My Message."));
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

// Keep only those suggestions that start with `prefix`, or return all of them when `prefix` is empty.
// `map!stripConst` turns `const(string)` into `string` — the suggestion providers are `const`, so
// element types inherit constness that we need to shed to match the method's return type.
private string[] filterSuggestions(R)(R suggestions, string prefix)
{
    import std.string: startsWith;

    // prefix may be empty
    return suggestions.filter!(str => str.startsWith(prefix))
        .map!((string s) => s).array;
}

package struct Command
{
    alias Parse = Result delegate(const Command[] cmdStack,ref RawParam param);

    struct Argument
    {
        const(ArgumentInfo)* info;

        Parse parse;
        Parse complete;

        bool opCast(T : bool)() const
        {
            return info !is null;
        }
    }

    private Parse[] parseFuncs;
    private Parse[] completeFuncs;

    private Parse getParseFunc(Parse[] funcs, size_t index)
    {
        return (stack, ref param)
        {
            idxParsedArgs[index] += param.value.length;
            return funcs[index](stack, param);
        };
    }


    auto findShortNamedArgument(string name)
    {
        auto res = arguments.findShortNamedArgument(name);
        if(!res.arg)
            return Argument.init;

        return Argument(res.arg, getParseFunc(parseFuncs, res.index), getParseFunc(completeFuncs, res.index));
    }

    auto findLongNamedArgument(string name)
    {
        auto res = arguments.findLongNamedArgument(name);
        if(!res.arg)
            return Argument.init;

        return Argument(res.arg, getParseFunc(parseFuncs, res.index), getParseFunc(completeFuncs, res.index));
    }



    string[] namedArgumentSuggestions(string prefix) const
    {
        return filterSuggestions(arguments.namedArguments.filter!((ref _) => !_.hidden).map!((ref _) => _.displayNames).join, prefix);
    }

    string[] subCommandSuggestions(string prefix) const
    {
        import std.string: startsWith;
        import std.uni: toUpper;

        // Match the same way `SubCommands.find` does: case-insensitive names are stored upper-cased in `names`
        // (in the same order as `displayNames`), so compare them against the upper-cased prefix.
        string[] result;
        foreach(ref info; subCommands.info)
        {
            const lookupPrefix = info.caseSensitive ? prefix : prefix.toUpper;

            foreach(i, name; info.names)
                if(name.startsWith(lookupPrefix))
                    result ~= info.caseSensitive ? info.displayNames[i] : completeTypedPrefix(prefix, lookupPrefix.length, info.displayNames[i]);
        }

        return result;
    }

    // Returns what the user typed (`prefix`) followed by the rest of the declared name, so that shells that filter
    // completions by the typed word don't drop the candidate. `upperPrefixLength` is the length of `prefix.toUpper`.
    // If no leading part of `declaredName` upper-cases to exactly `upperPrefixLength` code units (e.g. the prefix
    // ends in the middle of the upper-cased form of `ß`, which is `SS`), the declared name is returned as is.
    private static string completeTypedPrefix(string prefix, size_t upperPrefixLength, string declaredName)
    {
        import std.uni: toUpper;
        import std.utf: stride;

        size_t upperLength = 0;
        size_t pos = 0;
        while(upperLength < upperPrefixLength && pos < declaredName.length)
        {
            const next = pos + declaredName.stride(pos);
            upperLength += declaredName[pos .. next].toUpper.length;
            pos = next;
        }

        return upperLength == upperPrefixLength ? prefix ~ declaredName[pos .. $] : declaredName;
    }


    Arguments arguments;

    size_t[size_t] idxParsedArgs;
    size_t idxParsingPositional;

    auto getNextPositionalArgument()
    {
        alias tryIndex = (index)
        {
            auto res = arguments.findPositionalArgument(index);
            if(!res.arg)
                return Argument.init;

            // Argument can't accept more values
            if(idxParsedArgs.get(res.index, 0) >= res.arg.maxValuesCount.get)
                return Argument.init;

            return Argument(res.arg, getParseFunc(parseFuncs, res.index), getParseFunc(completeFuncs, res.index));
        };

        // Try current argument. If it doesn't work, try the next one
        auto res = tryIndex(idxParsingPositional);
        if(!res)
            res = tryIndex(++idxParsingPositional);

        return res;
    }


    private Restrictions argRestrictions;
    private Result delegate()[] cmdRestrictions;

    CommandInfo info;

    string displayName() const { return info.displayName; }

    SubCommands subCommands;
    Command delegate() [] subCommandCreate;
    Command delegate() defaultSubCommand;

    auto getSubCommand(string name) const
    {
        auto idx = subCommands.find(name);
        return idx != size_t(-1) ? subCommandCreate[idx] : null;
    }

    // Every check is run and all failures are reported: they are independent from each other, so
    // stopping at the first one would hide the rest of what is wrong with the command line.
    // Missing required arguments are not checked here - they are collected for the whole command
    // stack at once, see `missingRequiredArguments`.
    Result finalize(const Config config, Command[] stack)
    {
        auto res = Result.Success;

        foreach(fn; cmdRestrictions)
            res ~= fn();

        // https://github.com/andrey-zherikov/argparse/issues/231
        foreach (idx, argInfo; this.arguments.info) {
            // if argument was not provided in command line and has environment variable fallback
            if (idx !in this.idxParsedArgs && argInfo.envVar.length) {
                import std.process : environment;
                auto value = environment.get(argInfo.envVar);
                // The value might exist but be empty, in which case
                // we still want to take it into account
                // https://github.com/andrey-zherikov/argparse/issues/219
                if (value !is null) {
                    auto param = RawParam(&config, argInfo.displayName, [value]);
                    res ~= this.getParseFunc(this.parseFuncs, idx)(stack, param);
                }
            }
        }

        res ~= argRestrictions.check(idxParsedArgs);

        return res;
    }

    // Arguments that are required but were not provided, neither in the command line nor through an
    // environment variable. Meaningful only after `finalize` since that is what applies the fallback.
    const(ArgumentInfo)[] missingRequiredArguments() const
    {
        const(ArgumentInfo)[] res;

        foreach(idx, ref info; arguments.info)
            if(info.required && idx !in idxParsedArgs)
                res ~= info;

        return res;
    }


    auto helpInfo() const
    {
        alias group = (ref g) =>
            ArgumentGroupHelpInfo(
                name: g.name,
                description: g.description.get,
                argIndex: g.argIndex,
                );

        return CommandHelpInfo(
            name: displayName,
            usage: info.usage.get,
            description: info.description.get,
            epilog: info.epilog.get,
            arguments: arguments.info.map!((ref _) => _.helpInfo).array,
            userGroups: arguments.userGroups.map!group.array,
            requiredGroup: group(arguments.requiredGroup),
            optionalGroup: group(arguments.optionalGroup),
            subCommands: subCommands.info
                .filter!((ref _) => _.displayNames.length > 0 && _.displayNames[0].length > 0)
                .map!((ref _) => SubCommandHelpInfo(_.displayNames,
                                                    _.shortDescription.isSet ? _.shortDescription.get : _.description.get,
                                                    _.isDefaultSubCommand))
                .array
        );
    }
}

unittest
{
    import argparse.api.argument: NamedArgument, Required;

    struct T
    {
        @(NamedArgument.Required) string a;
        @NamedArgument            string b;
        @(NamedArgument.Required) string c;
    }

    alias names = (const(ArgumentInfo)[] args) => args.map!((ref _) => _.displayName).array;

    T t;
    auto cmd = createCommand!(Config.init)(t, CommandInfo.init);

    assert(names(cmd.missingRequiredArguments()) == ["-a","-c"]);

    // an argument that was provided in the command line is not missing anymore
    cmd.idxParsedArgs[0] = 1;
    assert(names(cmd.missingRequiredArguments()) == ["-c"]);

    cmd.idxParsedArgs[2] = 1;
    assert(cmd.missingRequiredArguments().length == 0);

    // optional arguments are never missing
    cmd.idxParsedArgs.clear();
    cmd.idxParsedArgs[1] = 1;
    assert(names(cmd.missingRequiredArguments()) == ["-a","-c"]);
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

private template HelpArgument(Config config)
{
    static if(config.addHelpArgument)
    {
        enum UDA = HelpArgumentUDA(config);
        enum Info = UDA.info;
    }
    else
    {
        alias UDA = AliasSeq!();
        alias Info = AliasSeq!();
    }
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package(argparse) template BasicCommand(Config config, COMMAND_TYPE)
{
    alias typeTraits = TypeTraits!(config, COMMAND_TYPE);

    alias argumentUDAs = AliasSeq!(typeTraits.argumentUDAs, HelpArgument!config.UDA);
    alias argumentInfos = AliasSeq!(typeTraits.argumentInfos, HelpArgument!config.Info);

    Command get(CommandInfo info)
    {
        Command res;

        res.info = info;
        res.arguments.add!(COMMAND_TYPE, [argumentInfos]);
        res.argRestrictions.add!(COMMAND_TYPE, [argumentInfos])(config);

        static if(is(typeof(typeTraits.subCommands)))
            res.subCommands.add([typeTraits.subCommands]);

        return res;
    }
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package(argparse) Command createCommand(Config config, COMMAND_TYPE, PARENT_COMMAND_TYPE...)
    (ref COMMAND_TYPE receiver,
    CommandInfo info,
    CommandHelpInfo delegate()[] getParentHelpInfo = [])
{
    alias typeTraits = TypeTraits!(config, COMMAND_TYPE);
    alias argumentUDAs = BasicCommand!(config, COMMAND_TYPE).argumentUDAs;

    Command res = BasicCommand!(config, COMMAND_TYPE).get(info);

    enum getArgumentParsingFunction(alias uda) =
         (const Command[] cmdStack, ref RawParam param) => ArgumentParsingFunction!uda(cmdStack, receiver, param);

    res.parseFuncs = [staticMap!(getArgumentParsingFunction, argumentUDAs)];

    enum getArgumentCompleteFunction(alias uda) =
        (const Command[] cmdStack, ref RawParam param) => ArgumentCompleteFunction!uda(cmdStack, receiver, param);

    res.completeFuncs = [staticMap!(getArgumentCompleteFunction, argumentUDAs)];

    static if(is(typeof(typeTraits.subCommands)))
    {
        alias createFunc(alias CMD) = () =>
            ParsingSubCommandCreate!(config,
                typeof(__traits(getMember, receiver, typeTraits.subCommandSymbol)),
                CMD.TYPE,
                PARENT_COMMAND_TYPE,
                COMMAND_TYPE
            )(
                __traits(getMember, receiver, typeTraits.subCommandSymbol),
                CMD,
                getParentHelpInfo ~ &res.helpInfo,
            );

        res.subCommandCreate = [staticMap!(createFunc, typeTraits.subCommands)];

        static if(is(typeof(typeTraits.defaultSubCommand)))
            res.defaultSubCommand = createFunc!(typeTraits.defaultSubCommand);

        // Config.requireSubCommand turns the requirement on, @Optional on the subcommand member opts out of it
        static if(config.requireSubCommand && typeTraits.subCommandRequired)
            res.cmdRestrictions ~= () {
                return (__traits(getMember, receiver, typeTraits.subCommandSymbol).isSet) ?
                    Result.Success :
                    Result.Error(config.errorExitCode, "Subcommand is required: ",
                        [typeTraits.subCommands].map!((ref _) => config.styling.subcommandName(_.displayName)).join(", "));
            };
    }

    return res;
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

private auto ParsingSubCommandCreate(Config config, TARGET, COMMAND_TYPE, PARENT_COMMAND_TYPE...)
    (ref TARGET target,
    CommandInfo info,
    CommandHelpInfo delegate()[] getParentHelpInfo)
if(isSubCommand!TARGET)
{
    alias create = (ref COMMAND_TYPE actualTarget) =>
        createCommand!(config, COMMAND_TYPE, PARENT_COMMAND_TYPE)(actualTarget, info);

    // Initialize if needed
    if(!target.isSetTo!COMMAND_TYPE)
    {
        static if(is(COMMAND_TYPE == class))
            target = new COMMAND_TYPE;
        else
            target = COMMAND_TYPE.init;
    }

    static if(TARGET.Types.length == 1)
        return target.matchCmd!create;
    else
    {
        return target.matchCmd!(create,
            function Command(_)
            {
                assert(false, "This should never happen");
            }
        );
    }
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
