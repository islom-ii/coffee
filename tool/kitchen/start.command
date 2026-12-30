#!/bin/zsh
cd -- "${0:A:h}" || exit 1
/usr/bin/python3 -B serve.py
if [[ $? -ne 0 ]]; then
  echo "Проверьте Wi-Fi и убедитесь, что кухня ещё не запущена. Нажмите Enter."
  read -r
fi
