# Subcommands

Sophisticated command line tools, like `git`, have many subcommands (e.g., `git clone`, `git commit`, `git push`, etc.),
each with its own set of arguments. There are few ways how to use subcommands with `argparse`.

## `Subcommand` type

General approach to declare subcommands is to use `SubCommand` type. This type is behaving like a `SumType` from standard library
with few additions:
- It allows no command to be chosen.
- It supports at most one default subcommand (see [below](#default-subcommand) for details).

> See [SubCommand](SubCommand.md) section in the Reference for more detailed description of `SubCommand` type.
>
{style="note"}

<code-block src="code_snippets/subcommands.d" lang="c++"/>

## Subcommands with shared common arguments

In some cases command line tool has arguments that are common across all subcommands. They can be specified as regular
arguments in a struct that represents the whole program:

<code-block src="code_snippets/subcommands_common_args.d" lang="c++"/>

## Subcommands of parent commands

Once a subcommand is selected in the command line, it can't be replaced by another one: only subcommands of the selected
subcommand are recognized after it. Names of subcommands of its parent commands are treated as regular values - they are
consumed by an argument that still accepts values, otherwise they are reported as unrecognized arguments. Named arguments
of parent commands are still recognized after a subcommand (see [above](#subcommands-with-shared-common-arguments)):

<code-block src="code_snippets/subcommands_parent.d" lang="c++"/>

## Subcommand name and aliases

Using type name as a subcommand name in command line might not be convenient, moreover, the same subcommand might have
multiple names in command line (e.g. short and long versions). `Command` UDA can be used to list all acceptable names for
a subcommand:

<code-block src="code_snippets/subcommands_names.d" lang="c++"/>

## Required subcommand

By default, a subcommand can be omitted in the command line. [`Config.requireSubCommand`](Config.md#requireSubCommand)
can be used to make it required: in that case the parsing fails with an error if a command that has subcommands got
none of them in the command line:

<code-block src="code_snippets/config_requireSubCommand.d" lang="c++"/>

An individual subcommand member can opt out of this requirement with `@Optional` UDA - such subcommand can always be
omitted in the command line. Note that a command that has a [default subcommand](#default-subcommand) never needs it
because such command always has a subcommand chosen.

<code-block src="code_snippets/subcommands_optional.d" lang="c++"/>

> `@Optional` has no effect unless `Config.requireSubCommand` is set.
>
{style="note"}

## Default subcommand

Default subcommand is one that is selected when user does not specify any subcommand in the command line.
To mark a subcommand as default, use `Default` template:

<code-block src="code_snippets/subcommands_default.d" lang="c++"/>

Default subcommand is also selected when the command line contains any of its arguments or subcommands. From that point
on it is the same as a subcommand that is specified explicitly: other subcommands of the parent command, as well as the
name of the default subcommand itself, are not recognized anymore (see [above](#subcommands-of-parent-commands)).

Default subcommand is marked with `(default)` next to its name in *Available commands* section on help screen of the
parent command:

```
Available commands:
  sum (default)
  min
  max
```

## Enumerating subcommands in CLI mixin

One of the possible ways to use subcommands with `argparse` is to list all subcommands in `CLI` mixin. Although this might
be a useful feature, it is very limited: `CLI` mixin only allows overriding of the `main` function for this case:

<code-block src="code_snippets/subcommands_enumerate.d" lang="c++"/>
