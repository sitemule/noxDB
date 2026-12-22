[![Open in Visual Studio Code](https://open.vscode.dev/badges/open-in-vscode.svg)](https://open.vscode.dev/sitemule/noxDB)
# noxDB – Not Only XML…

noxDB is an opensource framework that makes it easy to work with XML, JSON and SQL with one single approach - from within RPG.

You can find examples and documentation on the [Sitemule documentation website](https://sitemule.github.io/noxdb/about).

### Installation

Installation of noxDB should be done with `git` and `gmake` (GNU Make), which are available via `yum` - Here you can read more about yum:

[yum](https://bitbucket.org/ibmi/opensource/src/master/docs/yum/).

Also ensure that the open source tools are available in your path, according to this:

[set open source path](https://ibmi-oss-docs.readthedocs.io/en/latest/troubleshooting/SETTING_PATH.html)


This "master" branch is widely used, but the core graph is stored in EBCDIC. We are keeping this "master" as is and supporting it. However, for any new projects, rather use the "main" branch where everything is stored in UTF-8 and the prototypes have been cleaned up and have great new features.

```
ssh my_ibm_i
mkdir /prj
cd /prj
git -c http.sslVerify=false clone https://github.com/sitemule/noxDB.git
cd noxDB
gmake
```

This will create:

* The `NOXDB` library
* `NOXDB/JSONXML` service program.
* `NOXDB/QRPGLEREF.XMLPARSER` for the XML noxDB API prototypes.
* `NOXDB/QRPGLEREF.JSONPARSER` for the JSON noxDB API prototypes.
* `NOXDB/NOXDB` binding directory, with the `JSONXML` object on it.


### Build the distribution.

When you have made the project in library NOXDB, you can create the release as a savefile

```
ssh my_ibm_i
cd /prj/noxDB
gmake clean release
```

### Smoke test

After a build, run the smoke test on the IBM i against the library you built into:

```
gmake smoke BIN_LIB=MYLIB
```

`.sitemule/smoke.sh` compiles the test programs into that library and runs them: a core
check (parse, set, serialize and write JSON, XML and CSV stream files - `test/noxsmoke.rpgle`)
and every test in `issues/`. It prints a PASS or FAIL line per check and ends with a one-line
summary; the exit code is the number of failed checks. `RUN_LIB=OTHERLIB` runs the same
programs against another build (to see a test fail without its fix).

**A new issue test is part of the smoke run.** Name it `issues/issueNNNN.rpgle`: either give it
an `issues/issueNNNN.sh` that prints PASS / FAIL lines and exits with the number of failures,
or let it log its failed asserts (`json_joblog('ASSERT FAILED: ...')`) - the smoke run reads the job log. A test that
can not run unattended goes into the `SKIP` list in `.sitemule/smoke.sh` with the reason; one
that fails for a known, open finding into `KNOWN`, until the fix.

### Note
This "master" branch is widely used, but the core graph is stored in EBCDIC. we are keeping this "master" as is and support it. However, for any new projects rather use the "main" branch where anything is stored in UTF-8 and the prototypes has been cleaned up and have great new features.


### Further Reading

Want some further reading on noxDB?  See Andy Youens PowerWire article on [noxDB here.](https://powerwire.uk/noxdb-easily-use-json-in-rpg/)
