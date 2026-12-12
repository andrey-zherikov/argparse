module argparse.internal.booleanhelpers;

import argparse.result;

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

package(argparse) enum isBooleanFlag(T) =
    is(T == bool) ||
    is(T == R function(), R) ||
    is(T == R delegate(), R) ||
    is(T == R function(bool), R) ||
    is(T == R delegate(bool), R);

// Whether a flag of this type can be negated with `--no-<name>`: it has to receive the value, otherwise
// the negated form can't be distinguished from the regular one
package enum canBeNegated(T) =
    is(T == bool) ||
    is(T == R function(bool), R) ||
    is(T == R delegate(bool), R);

unittest
{
    assert(canBeNegated!bool);
    assert(canBeNegated!(void function(bool)));
    assert(canBeNegated!(void delegate(bool)));

    assert(!canBeNegated!(void function()));
    assert(!canBeNegated!(void delegate()));
    assert(!canBeNegated!int);
    assert(!canBeNegated!string);
}

unittest
{
    assert(isBooleanFlag!bool);

    assert(!isBooleanFlag!int);
    assert(!isBooleanFlag!float);
    assert(!isBooleanFlag!string);
    assert(!isBooleanFlag!(int[]));
}

unittest
{
    import std.meta;
    static foreach(R; AliasSeq!(void, Result, int, int[], string, float))
    {
        static foreach(T; AliasSeq!(
            R function(),
            R delegate(),
            R function(bool),
            R delegate(bool),
        ))
            assert(isBooleanFlag!T);

        static foreach(P; AliasSeq!(int, int[], string, float))
            static foreach(T; AliasSeq!(
                R function(P),
                R delegate(P),
            ))
                assert(!isBooleanFlag!T);
    }
}