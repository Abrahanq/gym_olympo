.PHONY: run run-v build-aab build-apk run-profile clean get analyze test format doctor devices help

SUPABASE_URL := https://keymibvvygnfmeamhanr.supabase.co
SUPABASE_ANON_KEY := sb_publishable_kFfpwEM3m3SmQjdk39QBhw_aOSn-Pb8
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

run:
	flutter run $(DART_DEFINES)

run-v: 
	flutter run -v $(DART_DEFINES)

run-profile:
	flutter run --profile $(DART_DEFINES)

build-aab:
	flutter build appbundle --release $(DART_DEFINES)

build-apk:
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
