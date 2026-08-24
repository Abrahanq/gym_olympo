.PHONY: run run-v build-aab build-apk run-profile clean get analyze test format doctor devices help comprobar-env

# Las credenciales viven en .env, que está en .gitignore. Copiar .env.example
# y completarlo. El guion de `-include` es para que `make help` funcione aunque
# el archivo todavía no exista.
-include .env

# Si falta, avisar aquí y no compilar: una app sin URL compila igual y falla
# recién al abrirse, con un error que no dice que faltaba una variable.
comprobar-env:
	@test -n "$(SUPABASE_URL)" || { \
	  echo "Falta SUPABASE_URL. Correr:  cp .env.example .env  y completarlo"; \
	  exit 1; }

DART_DEFINES := --dart-define=SUPABASE_URL=$(SUPABASE_URL) --dart-define=SUPABASE_ANON_KEY=$(SUPABASE_ANON_KEY)

help:
	@echo "Targets disponibles:"
	@echo "  run           - Ejecutar app en dispositivo/emulador"
	@echo "  run-v         - Ejecutar app en dispositivo/emulador en modo verbose"
	@echo "  run-profile   - Ejecutar en modo profile"
	@echo "  build-aab     - Build AAB para Play Store"
	@echo "  build-apk     - Build APK release"
	@echo "  clean         - Limpiar build"
	@echo "  get           - Descargar dependencias"
	@echo "  analyze       - Ejecutar linter"
	@echo "  test          - Ejecutar tests"
	@echo "  format        - Formatear código"
	@echo "  doctor        - Verificar entorno Flutter"
	@echo "  devices       - Listar dispositivos disponibles"

run: comprobar-env
	flutter run $(DART_DEFINES)

run-v: comprobar-env
	flutter run -v $(DART_DEFINES)

run-profile: comprobar-env
	flutter run --profile $(DART_DEFINES)

build-aab: comprobar-env
	flutter build appbundle --release $(DART_DEFINES)

build-apk: comprobar-env
	flutter build apk --release $(DART_DEFINES)

clean:
	flutter clean

get:
	flutter pub get

analyze:
	flutter analyze

test:
	flutter test

format:
	dart format .

doctor:
	flutter doctor -v

devices:
	flutter devices
