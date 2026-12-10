module argparse.api.argument;

import argparse.param;
import argparse.result;

import argparse.internal.arguments: ArgumentInfo;
import argparse.internal.argumentuda: ArgumentUDA, createArgumentUDA;
import argparse.internal.valueparser: ValueParser;
import argparse.internal.actionfunc;
import argparse.internal.novalueactionfunc;
import argparse.internal.parsefunc;
import argparse.internal.validationfunc;
import argparse.internal.utils: formatAllowedValues;

import std.typecons: Nullable;

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/// Public API for argument UDA
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

auto ref Description(T)(auto ref ArgumentUDA!T uda, string text)
{
    uda.info.description = text;
    return uda;
}

auto ref Description(T)(auto ref ArgumentUDA!T uda, string function() text)
{
    uda.info.description = text;
    return uda;
}

auto ref Required(T)(auto ref ArgumentUDA!T uda)
{
    uda.info.required = true;
    return uda;
}

auto ref Optional(T)(auto ref ArgumentUDA!T uda)
{
    uda.info.required = false;
    return uda;
}

auto ref Optional()  /// This one is for subcommands, it has to be here to mitigate D's case to not resolve same symbol
{
    struct Impl {}
    return Impl.init;
}

unittest
{
    // Empty sentinel that argparse.internal.typetraits.isOptional recognizes by type and by value
    assert(Optional() == Optional());
}

auto ref Hidden(T)(auto ref ArgumentUDA!T uda, bool hide = true)
{
    uda.info.hidden = hide;
    return uda;
}

/**
 * Controls whether a boolean flag can be negated with `--no-<name>`.
 * By default ,any `bool` and `function(bool)` member can be negatable.
 */
auto ref Negatable(T)(auto ref ArgumentUDA!T uda, bool negatable = true)
{
    uda.info.negatable = negatable;
    return uda;
}

auto ref Placeholder(T)(auto ref ArgumentUDA!T uda, string value)
{
    uda.info.placeholder = value;
    return uda;
}

auto ref PrintDefaultValueInHelp(T)(auto ref ArgumentUDA!T uda, bool print = true)
{
    uda.info.printDefaultValue = print;
    return uda;
}

auto ref PrintDefaultValueInHelp(T)(auto ref ArgumentUDA!T uda, Nullable!string function() value)
{
    uda.info.defaultValue = value;
    return uda;
}

auto ref NumberOfValues(T)(auto ref ArgumentUDA!T uda, size_t num)
{
    uda.info.minValuesCount = num;
    uda.info.maxValuesCount = num;
    return uda;
}

auto ref NumberOfValues(T)(auto ref ArgumentUDA!T uda, size_t min, size_t max)
{
    assert(min <= max);

    uda.info.minValuesCount = min;
    uda.info.maxValuesCount = max;
    return uda;
}

auto ref MinNumberOfValues(T)(auto ref ArgumentUDA!T uda, size_t min)
{
    assert(min <= uda.info.maxValuesCount.get(size_t.max));

    uda.info.minValuesCount = min;
    return uda;
}

auto ref MaxNumberOfValues(T)(auto ref ArgumentUDA!T uda, size_t max)
{
    assert(max >= uda.info.minValuesCount.get(0));

    uda.info.maxValuesCount = max;
    return uda;
}

/**
 * If no argument is provided on the command-line, falls back to the value of
 * the environment variable `variable`.
 *
 * Use it to provide a fallback mechanism for some variables, for example:
 * ```
 * @(NamedArgument("host").EnvFallback("GITHUB_SERVER"))
 * public string host = "https://my-default.example.com";
 * ```
 * The user can provide a `--host VALUE` argument, set the `GITHUB_SERVER`
 * environment variable, or use the default.
 */
auto ref EnvFallback(T)(auto ref ArgumentUDA!T uda, string variable)
{
    uda.info.envVar = variable;
    return uda;
}

unittest
{
    ArgumentUDA!(ValueParser!(void, void)) arg;
    assert(!arg.info.hidden);
    assert(!arg.info.required);
    assert(arg.info.minValuesCount.isNull);
    assert(arg.info.maxValuesCount.isNull);

    arg = arg.Description("desc").Placeholder("text");
    assert(arg.info.description.get == "desc");
    assert(arg.info.placeholder == "text");

    arg = arg.Description(() => "qwer").Placeholder("text");
    assert(arg.info.description.get == "qwer");

    assert(arg.info.negatable.isNull);

    arg = arg.Negatable;
    assert(arg.info.negatable == true);

    arg = arg.Negatable(false);
    assert(arg.info.negatable == false);

    assert(arg.info.printDefaultValue.isNull);
    assert(arg.info.defaultValue is null);

    arg = arg.PrintDefaultValueInHelp;
    assert(arg.info.printDefaultValue == true);

    arg = arg.PrintDefaultValueInHelp(false);
    assert(arg.info.printDefaultValue == false);

    arg = arg.PrintDefaultValueInHelp(() => Nullable!string("some value"));
    assert(arg.info.defaultValue() == "some value");

    arg = arg.Hidden.Required.NumberOfValues(10);
    assert(arg.info.hidden);
    assert(arg.info.required);
    assert(arg.info.minValuesCount == 10);
    assert(arg.info.maxValuesCount == 10);

    arg = arg.Optional.NumberOfValues(20,30);
    assert(!arg.info.required);
    assert(arg.info.minValuesCount == 20);
    assert(arg.info.maxValuesCount == 30);

    arg = arg.MinNumberOfValues(2).MaxNumberOfValues(3);
    assert(arg.info.minValuesCount == 2);
    assert(arg.info.maxValuesCount == 3);
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

auto PositionalArgument()
{
    auto arg = ArgumentUDA!(ValueParser!(void, void))(ArgumentInfo.init).Required();
    arg.info.positional = true;
    return arg;
}

auto PositionalArgument(string placeholder)
{
    return PositionalArgument().Placeholder(placeholder);
}

auto PositionalArgument(uint position)
{
    auto arg = ArgumentUDA!(ValueParser!(void, void))(ArgumentInfo.init).Required();
    arg.info.position = position;
    arg.info.positional = true;
    return arg;
}

auto PositionalArgument(uint position, string placeholder)
{
    return PositionalArgument(position).Placeholder(placeholder);
}

auto NamedArgument(string[] shortNames, string[] longNames)
{
    return ArgumentUDA!(ValueParser!(void, void))(ArgumentInfo(shortNames, longNames)).Optional();
}

auto NamedArgument(string[] names...)
{
    auto arg = NamedArgument([], []);
    arg.info.namesToSplit = names;
    return arg;
}

unittest
{
    auto arg = PositionalArgument("foo");
    assert(arg.info.required);
    assert(arg.info.positional);
    assert(arg.info.position.isNull);
    assert(arg.info.placeholder == "foo");
}

unittest
{
    auto arg = PositionalArgument(3, "foo");
    assert(arg.info.required);
    assert(arg.info.positional);
    assert(arg.info.position == 3);
    assert(arg.info.placeholder == "foo");
}

unittest
{
    auto arg = NamedArgument("f","foo");
    assert(!arg.info.required);
    assert(!arg.info.positional);
    assert(arg.info.shortNames == []);
    assert(arg.info.longNames == []);
    assert(arg.info.namesToSplit == ["f","foo"]);
}

unittest
{
    auto arg = NamedArgument(["f","foo"]);
    assert(!arg.info.required);
    assert(!arg.info.positional);
    assert(arg.info.shortNames == []);
    assert(arg.info.longNames == []);
    assert(arg.info.namesToSplit == ["f","foo"]);
}

unittest
{
    auto arg = NamedArgument(["f"],["foo"]);
    assert(!arg.info.required);
    assert(!arg.info.positional);
    assert(arg.info.shortNames == ["f"]);
    assert(arg.info.longNames == ["foo"]);
    assert(arg.info.namesToSplit == []);
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

auto AllowNoValue(VALUE, T)(ArgumentUDA!T uda, VALUE valueToUse)
{
    return ActionNoValueImpl(uda,SetValue(valueToUse));
}

auto ForceNoValue(VALUE, T)(ArgumentUDA!T uda, VALUE valueToUse)
{
    auto desc = AllowNoValue(uda, valueToUse);
    desc.info.minValuesCount = 0;
    desc.info.maxValuesCount = 0;
    return desc;
}

unittest
{
    auto uda = NamedArgument.AllowNoValue("value");
    assert(is(typeof(uda) : ArgumentUDA!(ValueParser!(void, string))));
    assert(uda.info.minValuesCount == 0);
}

unittest
{
    auto uda = NamedArgument.ForceNoValue("value");
    assert(is(typeof(uda) : ArgumentUDA!(ValueParser!(void, string))));
    assert(uda.info.minValuesCount == 0);
    assert(uda.info.maxValuesCount == 0);
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/// Parsing customization

auto PreValidation(T, RETURN, VALUE)(ArgumentUDA!T uda, RETURN function(VALUE value) func)
if((is(string : VALUE) || is(string[] : VALUE) || is(RawParam : VALUE)) &&
    (is(RETURN == bool) || is(RETURN == Result)))
{
    auto desc = createArgumentUDA(uda.info, uda.valueParser.changePreValidation(ValidationFunc!string(func)));

    return desc;
}

///////////////////////////

private auto ParseImpl(RECEIVER, FUNC,T)(ArgumentUDA!T uda, FUNC func)
{
    auto desc = createArgumentUDA(uda.info, uda.valueParser.changeParse(ParseFunc!RECEIVER(func)));

    static if(is(RECEIVER == string))
        desc.info.minValuesCount = desc.info.maxValuesCount = 1;
    else
    {
        desc.info.minValuesCount = 0;
        desc.info.maxValuesCount = size_t.max;
    }

    return desc;
}

auto Parse(T, RECEIVER, VALUE)(ArgumentUDA!T uda, RECEIVER function(VALUE value) func)
if((is(string : VALUE) || is(string[] : VALUE) || is(RawParam : VALUE)))
{
    return ParseImpl!RECEIVER(uda, func);
}

auto Parse(T, RETURN, RECEIVER)(ArgumentUDA!T uda, RETURN function(ref RECEIVER receiver, RawParam param) func)
if(is(RETURN == void) || is(RETURN == bool) || is(RETURN == Result))
{
    return ParseImpl!RECEIVER(uda, func);
}

///////////////////////////

auto Validation(T, RETURN, VALUE)(ArgumentUDA!T uda, RETURN function(VALUE value) func)
if(is(RETURN == bool) || is(RETURN == Result))
{
    static if(!is(VALUE == Param!TYPE, TYPE))
        alias TYPE = VALUE;

    auto desc = createArgumentUDA(uda.info, uda.valueParser.changeValidation(ValidationFunc!TYPE(func)));

    return desc;
}

///////////////////////////

auto Action(T, RETURN, RECEIVER, VALUE)(ArgumentUDA!T uda, RETURN function(ref RECEIVER receiver, VALUE value) func)
if(is(RETURN == void) || is(RETURN == bool) || is(RETURN == Result))
{
    static if(!is(VALUE == Param!TYPE, TYPE))
        alias TYPE = VALUE;

    auto desc = createArgumentUDA(uda.info, uda.valueParser.changeAction(ActionFunc!(RECEIVER, TYPE)(func)));

    return desc;
}

///////////////////////////
private auto ActionNoValueImpl(T, RECEIVER)(ArgumentUDA!T uda, NoValueActionFunc!RECEIVER func)
{
    auto desc = createArgumentUDA(uda.info, uda.valueParser.changeNoValueAction(func));
    desc.info.minValuesCount = 0;
    return desc;
}

package auto ActionNoValue(T, RECEIVER)(ArgumentUDA!T uda, Result function(ref RECEIVER receiver, Param!void param) func)
{
    return ActionNoValueImpl(uda, NoValueActionFunc!RECEIVER(func));
}

///////////////////////////

unittest
{
    auto uda = NamedArgument.PreValidation((RawParam _) => true);
    assert(is(typeof(uda) == ArgumentUDA!(ValueParser!(void, void))));
}

unittest
{
    auto uda = NamedArgument.Parse((string _) => _);
    assert(is(typeof(uda) == ArgumentUDA!(ValueParser!(string, void))));
    assert(uda.info.minValuesCount == 1);
    assert(uda.info.maxValuesCount == 1);
}

unittest
{
    auto uda = NamedArgument.Parse((string[] _) => _);
    assert(is(typeof(uda) == ArgumentUDA!(ValueParser!(string[], void))));
    assert(uda.info.minValuesCount == 0);
    assert(uda.info.maxValuesCount == size_t.max);
}

unittest
{
    auto uda = NamedArgument.Validation((RawParam _) => true);
    assert(is(typeof(uda) == ArgumentUDA!(ValueParser!(string[], void))));
}

unittest
{
    auto uda = NamedArgument.Action((ref string _1, RawParam _2) {});
    assert(is(typeof(uda) == ArgumentUDA!(ValueParser!(string[], string))));
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


auto AllowedValues(TYPE, T)(ArgumentUDA!T uda, TYPE[] values...)
{
    auto desc = createArgumentUDA(uda.info, uda.valueParser.changeValidation(ValueInList(values)));
    if(desc.info.placeholder.length == 0)
        desc.info.placeholder = formatAllowedValues(values);

    return desc;
}

unittest
{
    assert(NamedArgument.AllowedValues(1, 3, 5).info.placeholder == "{1,3,5}");
}

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

private struct CounterParsingFunction
{
    static Result parseParameter(T)(ref T receiver, RawParam param)
    {
        assert(param.value.length == 0);

        ++receiver;

        return Result.Success;
    }
}

auto Counter(T)(ArgumentUDA!T uda)
{
    auto desc = ArgumentUDA!CounterParsingFunction(uda.info);
    desc.info.minValuesCount = 0;
    desc.info.maxValuesCount = 0;
    return desc;
}


unittest
{
    auto uda = NamedArgument.Counter();
    assert(is(typeof(uda) : ArgumentUDA!TYPE, TYPE));
    assert(is(TYPE));
    assert(!is(TYPE == void));
    assert(uda.info.minValuesCount == 0);
    assert(uda.info.maxValuesCount == 0);
}
