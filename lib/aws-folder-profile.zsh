# Set AWS_PROFILE only inside the folders that use it.
#
# Each line of the map file is a folder and an AWS profile name, `#` starts a comment:
#     ~/dev/some-client-repo  some-client
# Inside a listed folder (or below it) AWS_PROFILE is that profile; outside every listed
# folder it is unset again, so the aws CLI and SDKs find no credentials there (keep no
# [default] profile in ~/.aws). A longer matching folder wins over a shorter one. An
# AWS_PROFILE you exported yourself is left alone.
#
# The map is local to this machine, never committed: folder names can name clients.
# Example: aws-folder-profiles.example beside this file's repo root.

: ${AWS_FOLDER_PROFILES_FILE:=${XDG_CONFIG_HOME:-$HOME/.config}/aws-folder-profiles/folders}

aws_folder_profile_apply() {
  local here=${PWD:A} best_dir= best_profile= dir profile line
  if [[ -r $AWS_FOLDER_PROFILES_FILE ]]; then
    while IFS= read -r line || [[ -n $line ]]; do
      line=${line%%\#*}
      local -a parts=(${=line})
      (( ${#parts} == 2 )) || continue
      dir=${~parts[1]}
      dir=${dir:A}
      profile=${parts[2]}
      if [[ $here == $dir || $here == $dir/* ]] && (( ${#dir} > ${#best_dir} )); then
        best_dir=$dir best_profile=$profile
      fi
    done < $AWS_FOLDER_PROFILES_FILE
  fi

  if [[ -n $best_profile ]]; then
    # Respect a profile the user exported by hand.
    if [[ -z ${AWS_PROFILE:-} || $AWS_PROFILE == ${_AWS_FOLDER_PROFILE_SET:-} ]]; then
      export AWS_PROFILE=$best_profile
      _AWS_FOLDER_PROFILE_SET=$best_profile
    fi
  elif [[ -n ${_AWS_FOLDER_PROFILE_SET:-} ]]; then
    [[ ${AWS_PROFILE:-} == $_AWS_FOLDER_PROFILE_SET ]] && unset AWS_PROFILE
    unset _AWS_FOLDER_PROFILE_SET
  fi
  return 0
}

autoload -Uz add-zsh-hook
add-zsh-hook chpwd aws_folder_profile_apply
aws_folder_profile_apply
