module argparse.internal.argumentuda;

import argparse.config;
import argparse.param;
import argparse.result;
import argparse.internal.arguments: ArgumentInfo;
import argparse.internal.valueparser: parseParameter;

import std.typecons: Nullable;

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package(argparse) auto createArgumentUDA(ValueParser)(ArgumentInfo info, ValueParser valueParser)
{
    return ArgumentUDA!ValueParser(info, valueParser);
}

package(argparse) struct ArgumentUDA(ValueParser)
{
    package(argparse) ArgumentInfo info;

    package(argparse) ValueParser valueParser;

    package Result parse(COMMAND_STACK, RECEIVER)(const COMMAND_STACK cmdStack, ref RECEIVER receiver, RawParam param)
    {
        static assert(!is(RECEIVER == T*, T));
        try
        {

            return valueParser.parseParameter(receiver, param);
        }
        catch(Exception e)
        {
            return Result.Error(param.config.errorExitCode, "Argument '", param.config.styling.argumentName(param.name), ": ", e.msg);
        }
    }

    package auto addDefaultUDA(T)(ArgumentUDA!T uda)
    {
        auto newInfo = info;

        if(newInfo.shortNames.length == 0) newInfo.shortNames = uda.info.shortNames;
        if(newInfo.longNames.length == 0) newInfo.longNames = uda.info.longNames;
        if(newInfo.placeholder.length == 0) newInfo.placeholder = uda.info.placeholder;
        if(!newInfo.description.isSet()) newInfo.description = uda.info.description;
        if(newInfo.position.isNull()) newInfo.position = uda.info.position;
        if(!newInfo.positional) newInfo.positional = uda.info.positional;
        if(newInfo.minValuesCount.isNull()) newInfo.minValuesCount = uda.info.minValuesCount;
        if(newInfo.maxValuesCount.isNull()) newInfo.maxValuesCount = uda.info.maxValuesCount;
        if(newInfo.printDefaultValue.isNull()) newInfo.printDefaultValue = uda.info.printDefaultValue;
        if(newInfo.defaultValue is null) newInfo.defaultValue = uda.info.defaultValue;
        if(newInfo.negatable.isNull()) newInfo.negatable = uda.info.negatable;

        auto newValueParser = valueParser.addDefaults(uda.valueParser);

        return createArgumentUDA(newInfo, newValueParser);
    }

    auto addTypeDefaults(T)()
    {
        static assert(!is(T == P*, P));

        static if(__traits(hasMember, valueParser, "addTypeDefaults"))
            return createArgumentUDA(info, valueParser.addTypeDefaults!T);
        else
            return this;
    }
}

unittest
{
    struct S(string value)
    {
        string str = value;
        auto addDefaults(T)(T s) {
            static if(value.length == 0)
                return s;
            else
                return this;
        }
    }

    ArgumentUDA!(S!"foo1") arg1;
    arg1.info.shortNames = ["a1","b1"];
    arg1.info.longNames = ["aa1","bb1"];
    arg1.info.placeholder = "ph1";
    arg1.info.description = "des1";
    arg1.info.position = 1;
    arg1.info.positional = true;
    arg1.info.minValuesCount = 2;
    arg1.info.maxValuesCount = 3;
    arg1.info.printDefaultValue = true;
    arg1.info.defaultValue = () => Nullable!string("def1");
    arg1.info.negatable = true;

    ArgumentUDA!(S!"foo2") arg2;
    arg2.info.shortNames = ["a2","b2"];
    arg2.info.longNames = ["aa2","bb2"];
    arg2.info.placeholder = "ph2";
    arg2.info.description = "des2";
    arg2.info.position = 10;
    arg1.info.positional = true;
    arg2.info.minValuesCount = 20;
    arg2.info.maxValuesCount = 30;
    arg2.info.printDefaultValue = false;
    arg2.info.defaultValue = () => Nullable!string("def2");
    arg2.info.negatable = false;

    {
        // values shouldn't be changed
        auto res = arg1.addDefaultUDA(arg2);
        assert(res.info.shortNames == ["a1", "b1"]);
        assert(res.info.longNames == ["aa1", "bb1"]);
        assert(res.info.placeholder == "ph1");
        assert(res.info.description.get == "des1");
        assert(res.info.position.get == 1);
        assert(res.info.minValuesCount == 2);
        assert(res.info.maxValuesCount == 3);
        assert(res.info.printDefaultValue == true);
        assert(res.info.defaultValue() == "def1");
        assert(res.info.negatable == true);
        assert(res.valueParser.str == "foo1");
    }

    {    // values should be changed
        auto res = ArgumentUDA!(S!"").init.addDefaultUDA(arg1);
        assert(res.info.shortNames == ["a1", "b1"]);
        assert(res.info.longNames == ["aa1", "bb1"]);
        assert(res.info.placeholder == "ph1");
        assert(res.info.description.get == "des1");
        assert(res.info.position.get == 1);
        assert(res.info.minValuesCount == 2);
        assert(res.info.maxValuesCount == 3);
        assert(res.info.printDefaultValue == true);
        assert(res.info.defaultValue() == "def1");
        assert(res.info.negatable == true);
        assert(res.valueParser.str == "foo1");
    }
}
