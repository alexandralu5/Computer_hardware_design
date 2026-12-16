# Общие настройки Bash. Переменная SOC09_TOOLS задаёт каталог автономной
# установки. Пустое значение оставляет только системные инструменты и venv.
tools_dir=${SOC09_TOOLS-"$HOME/soc09-tools"}
project_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

if [[ -n "$tools_dir" && -d "$tools_dir/usr/bin" ]]; then
    # Системные программы имеют приоритет над распакованными пакетами.
    export PATH="$PATH:$tools_dir/packages/bin:$tools_dir/usr/bin"
    lib_dir="$tools_dir/usr/lib/$(uname -m)-linux-gnu"
    if [[ -d "$lib_dir" ]]; then
        export LD_LIBRARY_PATH="${LD_LIBRARY_PATH:+$LD_LIBRARY_PATH:}$lib_dir"
    fi
fi

# Активное окружение пользователя имеет приоритет над локальным .venv.
# Добавляем исполняемые файлы в PATH без выполнения сценария активации.
if [[ -z "${VIRTUAL_ENV:-}" && -x "$project_dir/.venv/bin/python3" ]]; then
    export VIRTUAL_ENV="$project_dir/.venv"
    export PATH="$VIRTUAL_ENV/bin:$PATH"
fi
if [[ -z "${VIRTUAL_ENV:-}" && -n "$tools_dir" && -d "$tools_dir/packages" ]]; then
    export PYTHONPATH="${PYTHONPATH:+$PYTHONPATH:}$tools_dir/packages"
fi
