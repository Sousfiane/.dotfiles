## History file configuration
HISTFILE=${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history
[[ -d ${HISTFILE:h} ]] || mkdir -p -m 700 "${HISTFILE:h}"      # zsh doesn't make it
[[ -e $HISTFILE || ! -f $HOME/.zhistory ]] || mv "$HOME/.zhistory" "$HISTFILE"     # where it was before
HISTSIZE=10000
SAVEHIST=10000
WORDCHARS=${WORDCHARS//\/[&.;]}                                 # Don't consider certain characters part of the word

## History command configuration
setopt histignorealldups                                       # If a new command is a duplicate, remove the older one
setopt inc_append_history                                       # save commands are added to the history immediately, otherwise only when shell exits.
setopt histignorespace                                          # Don't save commands that start with space
