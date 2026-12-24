# Verification

Do not add automated tests to Orchard unless Nick explicitly asks for them.
This is a personal dotfiles repository. Verify changes with syntax checks and
live behavior as appropriate.

# Installing software

Installing or setting up software on one of these machines means writing
or extending a feature's idempotent `install.sh`. That file is the only
installer: never write a separate one-off script (in `/tmp` or anywhere
else) beside it, even for the `sudo` steps. Nick runs the feature's
`install.sh` himself.

Load the `orchard` skill before proposing how to install something, not
only before writing the feature.
