# Лабораторная работа №7. Spring Boot и Maven

**Высокоуровневые методы программирования**

Неверов Никита Евгеньевич и Станковский Павел

Консольное приложение проверяет право пользователя на ресурс, наследование разрешений и лимит объёма. Приложение хранит пользователей и права в файловой H2. Spring Boot собирает компоненты, а запуском CLI управляет `CommandLineRunner`.

## Сборка и запуск

Нужны JDK 17 или новее, Bash и доступ к Maven Central при первой сборке. Maven Wrapper установит Maven 3.9.16. В Windows команды Bash можно выполнить в Git Bash или WSL. Для сборки в PowerShell доступна команда `./mvnw.cmd clean package`. В IntelliJ IDEA откройте корневой `pom.xml` как Maven-проект.

Команды из корня проекта собирают JAR и инициализируют учебную базу.

```bash
./mvnw clean package
bash scripts/init-db.sh
java -jar target/app-all.jar --login alice --password qwerty --action read --resource A.B.C --volume 10
echo $?
```

Команда проверки возвращает код `0` и завершается без вывода. Приложение печатает справку при `--help`. Повторная инициализация сохраняет существующую базу. Путь задаётся через `LAB_DB_PATH` без расширения `.mv.db`. По умолчанию используется `data/access`.

Запуск через Maven после создания базы.

```bash
./mvnw spring-boot:run '-Dspring-boot.run.arguments=--login alice --password qwerty --action read --resource A.B.C --volume 10'
```

## Архитектура и внедрение зависимостей

| Слой | Ответственность |
| --- | --- |
| `domain` | Доменные модели, правила наследования разрешений |
| `application` | Сценарий проверки доступа и интерфейсы репозиториев и проверки пароля |
| `infrastructure` | Чтение H2 через JDBC и проверка пароля |
| `presentation` | Разбор аргументов, справка и сопоставление результата с кодом выхода |

Spring регистрирует сценарий как `@Service`, JDBC-адаптеры как `@Repository`, а обработчик CLI и другие компоненты как `@Component`. Конфигурация `AccessConfiguration` создаёт бины для пути H2, сеанса JDBC и вывода справки. Сценарий получает репозитории и проверку пароля через конструктор. Обработчик передаёт исходные аргументы парсеру, закрывает JDBC-сеанс и возвращает код через `ExitCodeGenerator`.

Веб-режим отключён через `spring.main.web-application-type=none`. Уровень Logback `INFO` записывается только в файл `logs/access.log`. Другой файл можно задать через `LAB_LOG_FILE`. Записи содержат код результата и сведения о сбоях базы. Пароль и полный набор аргументов в журнал не передаются.

## Тесты и покрытие

| Команда | Действие |
| --- | --- |
| `./mvnw clean` | Удаляет результаты предыдущей сборки |
| `./mvnw compile` | Компилирует Kotlin |
| `./mvnw test` | Запускает JUnit, включая тесты JDBC |
| `./mvnw package` | Собирает `target/app-all.jar` с зависимостями |
| `./mvnw clean verify` | Запускает JUnit и проверки упакованного CLI, формирует JaCoCo XML |
| `bash scripts/build.sh`, `bash scripts/test.sh`, `bash scripts/coverage.sh` | Выполняют соответствующие команды Maven для прежних сценариев запуска |

Интеграционные проверки используют временную базу H2. Они проверяют права, лимиты, коды ошибок, отсутствие лишнего вывода и запись результата в журнал. XML покрытия находится в `target/site/jacoco/jacoco.xml`.

## CI, CD и сдача

[CI](.github/workflows/ci.yml) запускается для PR в основную ветку. Он выполняет Maven `verify` и анализ SonarCloud. [CD](.github/workflows/cd.yml) проверяет коммит основной ветки, собирает Docker-образ, запускает проверки контейнера и публикует образ и GitHub Release. Оба процесса отправляют итог в Telegram.

Основная ветка репозитория называется `master`. В **Settings → Secrets and variables → Actions** задайте значения для этого репозитория.

| Тип | Имя | Значение |
| --- | --- | --- |
| Variable | `SONAR_ORGANIZATION`, `SONAR_PROJECT_KEY` | Ключи организации и нового проекта SonarCloud |
| Variable | `DOCKERHUB_IMAGE` | Имя публичного образа в формате `owner/repository` |
| Secret | `SONAR_TOKEN` | Токен анализа SonarCloud |
| Secret | `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN` | Учётная запись Docker Hub и токен публикации |
| Secret | `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` | Токен бота и ID чата-получателя |

В SonarCloud импортируйте этот репозиторий и выберите анализ через CI, выключив **Automatic Analysis**. Для сдачи откройте PR из `dev` в `master` и отправьте ссылку на него.

Локальная сборка контейнера после успешного `verify`.

```bash
docker build -t kotlin-access:local .
bash scripts/docker-smoke.sh kotlin-access:local
```

Spring Boot, H2, JUnit и JaCoCo объявлены в [pom.xml](pom.xml). H2 входит в JAR как отдельная вложенная зависимость с исходным текстом лицензии. [Исходники H2](https://github.com/h2database/h2database/tree/version-2.4.240)
