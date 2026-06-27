# claude-terminal-router

Switch between Claude Code settings profiles and launch the right one.

Each `settings.<name>` file is a profile. The script symlinks the chosen profile to `~/.claude/settings.json`, then launches `claude`.

```
./script.sh claude     # launch with profile "claude"
./script.sh 1          # launch with first listed profile
./script.sh            # interactive menu
```
