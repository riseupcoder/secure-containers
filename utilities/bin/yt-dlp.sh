foot -e podman run --rm -it \
  --read-only \
  --cap-drop=ALL \
  --security-opt no-new-privileges \
  -v $HOME/.containers/.yt-dlp:/home/user:rw,Z \
  --userns=keep-id \
  yt-dlp
