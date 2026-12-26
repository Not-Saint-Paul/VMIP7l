#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
app_jar=target/app-all.jar
if [[ ! -s "$app_jar" ]]; then
  printf 'Сначала соберите приложение командой bash ./scripts/build.sh.\n' >&2
  exit 1
fi

check_imports() {
  local folder="src/main/kotlin/lab1/$1"
  local forbidden="$2"
  local status=0
  if [[ ! -d "$folder" ]]; then
    printf 'FAIL: каталог слоя не найден: %s\n' "$folder" >&2
    exit 1
  fi
  grep -rE --include='*.kt' "^[[:space:]]*import[[:space:]]+($forbidden)" "$folder" || status=$?
  case "$status" in
    0) printf 'FAIL: недопустимая зависимость в %s\n' "$folder" >&2; exit 1 ;;
    1) ;;
    *) printf 'FAIL: не удалось проверить импорты в %s\n' "$folder" >&2; exit "$status" ;;
  esac
}
check_imports domain 'lab1\.(application|infrastructure|presentation)|java\.|kotlinx\.|org\.springframework\.'
check_imports application 'lab1\.(infrastructure|presentation)|java\.|kotlinx\.'
check_imports presentation 'lab1\.infrastructure'
check_imports infrastructure 'lab1\.presentation'
printf 'Правила зависимостей между слоями соблюдены.\n'

java_options=(-XX:TieredStopAtLevel=1 -XX:-UsePerfData)
if [[ -n "${LAB_JACOCO_AGENT_OPTION:-}" ]]; then
  java_options+=("$LAB_JACOCO_AGENT_OPTION")
fi

stage="$(mktemp -d target/.cli.XXXXXX)"
trap 'rm -rf -- "$stage"' EXIT

export LAB_DB_PATH="$PWD/$stage/access"
export LAB_LOG_FILE="$PWD/$stage/access.log"
bash ./scripts/init-db.sh

sql_file="$stage/test-change.sql"
apply_sql() {
  printf '%s\n' "$2" > "$sql_file"
  java -Dloader.main=org.h2.tools.RunScript -cp "$app_jar" org.springframework.boot.loader.launch.PropertiesLauncher \
    -url "jdbc:h2:file:$1" -user sa -script "$sql_file"
}

pass=0
total=0
expected_output() {
  [[ ! -s "$stage/cli.err" ]] || return 1
  case "$1" in
    1) grep -q '^Использование:' "$stage/cli.out" ;;
    7) [[ ! -s "$stage/cli.out" ]] || grep -q '^Использование:' "$stage/cli.out" ;;
    *) [[ ! -s "$stage/cli.out" ]] ;;
  esac
}

check() {
  local expected="$1"
  local description="$2"
  local actual=0
  shift 2
  total=$((total + 1))
  java "${java_options[@]}" -jar "$app_jar" "$@" >"$stage/cli.out" 2>"$stage/cli.err" || actual=$?
  if [[ "$actual" -eq "$expected" ]] && expected_output "$expected"; then
    printf 'OK   %s\n' "$description"
    pass=$((pass + 1))
  else
    printf 'FAIL %s (ожидалось %s, получено %s, проверка вывода)\n' "$description" "$expected" "$actual"
    cat "$stage/cli.out" "$stage/cli.err"
  fi
}

alice=(--login alice --password qwerty)
bob=(--login bob --password 12345)
carol=(--login carol --password secret)

check 0 'alice читает ресурс по унаследованному праву' "${alice[@]}" -a read -r A.B.C -v 10
check 1 'длинный флаг справки' --help
check 1 'короткий флаг справки' -h
check 2 'неверный пароль' -l alice -p wrong -a read -r A -v 1
check 3 'несуществующий логин' -l nobody -p wrong -a read -r A -v 1
check 4 'неизвестное действие' "${alice[@]}" -a fly -r A -v 1
check 5 'bob не может писать в A.B.C' "${bob[@]}" -a write -r A.B.C -v 1
check 6 'несуществующий ресурс' "${alice[@]}" -a read -r A.B.X -v 1
check 7 'неверный символ в сегменте' "${alice[@]}" -a read -r A.B-C -v 1
check 8 'лимит вложенного ресурса превышен' "${alice[@]}" -a read -r A.B.C -v 11
check 0 'alice выполняет действие на A.B' "${alice[@]}" -a execute -r A.B -v 50
check 0 'bob читает A' "${bob[@]}" -a read -r A -v 100
check 0 'carol наследует запись в D.E' "${carol[@]}" -a write -r D.E -v 20
check 0 'alice наследует execute в A.B.C' "${alice[@]}" -a execute -r A.B.C -v 0
check 7 'пропущен обязательный параметр' "${alice[@]}" -a read -r A
check 7 'отрицательный объём' "${alice[@]}" -a read -r A -v -1
check 7 'пустой сегмент пути' "${alice[@]}" -a read -r A..B -v 1
check 0 'действие в верхнем регистре' "${alice[@]}" -a READ -r A -v 1
check 5 'права другой ветки отсутствуют' "${alice[@]}" -a read -r D -v 1
check 8 'лимит дочернего ресурса D.E' "${carol[@]}" -a write -r D.E -v 21
check 7 'формат проверяется до действия' "${alice[@]}" -a fly -r A..B -v 1
check 4 'действие проверяется до логина' -l nobody -p wrong -a fly -r A -v 1
check 2 'пароль проверяется до существования ресурса' -l alice -p wrong -a read -r X -v 1
check 5 'права проверяются раньше лимита' "${bob[@]}" -a write -r A.B.C -v 11
check 127 'неизвестная опция возвращает код 127 без вывода' --unknown
check 127 'нецелый объём возвращает код 127 без вывода' "${alice[@]}" -a read -r A -v abc

check 127 'повтор флага через второй псевдоним' "${alice[@]}" -l alice -a read -r A -v 1
check 127 'одиночный -- обрабатывается парсером приложения' --
check 2 'значение опции -- передаётся парсеру без изменений' -l alice -p -- -a read -r A -v 1

missing_database="$PWD/$stage/missing"
LAB_DB_PATH="$missing_database" check 1 'справка доступна без базы данных' --help
LAB_DB_PATH="$missing_database" check 7 'ошибка формата проверяется без базы' "${alice[@]}" -a read -r A..B -v 1
LAB_DB_PATH="$missing_database" check 4 'неизвестное действие проверяется без базы' "${alice[@]}" -a fly -r A -v 1
LAB_DB_PATH="$missing_database" check 9 'неинициализированная база даёт ошибку подключения' "${alice[@]}" -a read -r A -v 1
if [[ -e "$missing_database.mv.db" ]]; then
  printf 'FAIL: приложение создало базу при проверке доступа.\n' >&2
  exit 1
fi

empty_database="$PWD/$stage/empty"
apply_sql "$empty_database" 'CREATE TABLE probe (id INT);'
LAB_DB_PATH="$empty_database" check 10 'база без схемы даёт ошибку SQL' "${alice[@]}" -a read -r A -v 1

apply_sql "$LAB_DB_PATH" "UPDATE access_resource SET max_volume = 7 WHERE resource_path = 'A.B.C';"
check 8 'лимит берётся из файла после изменения SQL' "${alice[@]}" -a read -r A.B.C -v 10
bash ./scripts/init-db.sh
check 8 'повторная инициализация сохраняет изменённый лимит' "${alice[@]}" -a read -r A.B.C -v 10

if ! grep -Fq 'CLI completed with exit code 0' "$LAB_LOG_FILE" ||
  grep -Fq 'qwerty' "$LAB_LOG_FILE"; then
  printf 'FAIL: ожидается журнал CLI без пароля.\n' >&2
  exit 1
fi

printf '%s/%s проверок CLI прошло.\n' "$pass" "$total"
[[ "$pass" -eq "$total" ]]
