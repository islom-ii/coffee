.PHONY: get gen analyze test run-dev run-prod apk-prod aab-prod clean local apk-local
get:
	flutter pub get
gen:
	dart run build_runner build --delete-conflicting-outputs
analyze:
	flutter analyze
test:
	flutter test
	node --test functions/domain.test.js
local:
	flutter run -d macos -t lib/main.dart
run-dev:
	flutter run --flavor dev -t lib/main_dev.dart
run-prod:
	flutter run --flavor prod -t lib/main_prod.dart
apk-local:
	python3 tool/local_apk.py
apk-prod:
	test -f android/key.properties
	flutter build apk --flavor prod -t lib/main_prod.dart --release
aab-prod:
	test -f android/key.properties
	flutter build appbundle --flavor prod -t lib/main_prod.dart --release
clean:
	flutter clean
