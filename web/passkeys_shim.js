// Shim del "Passkeys Web SDK" que espera el plugin passkeys_web
// (dependencia transitiva de supabase_flutter >= 2.10).
//
// Sin un objeto global `PasskeyAuthenticator`, el registro del plugin
// lanza una excepción antes de runApp() y la app queda en blanco.
// Esta app no usa passkeys (auth por email/password), así que basta
// con exponer la interfaz mínima. Si algún día se usa login con
// passkeys, sustituir este shim por el bundle.js oficial:
// https://github.com/corbado/flutter-passkeys/releases
(function () {
  'use strict';

  var NOT_SUPPORTED = JSON.stringify({
    code: 'unknown',
    message: 'Passkeys no disponible: la app usa passkeys_shim.js sin el SDK completo.',
    details: '',
  });

  window.PasskeyAuthenticator = {
    init: function () {},

    register: function (_params) {
      return Promise.reject(NOT_SUPPORTED);
    },

    login: function (_params) {
      return Promise.reject(NOT_SUPPORTED);
    },

    cancelCurrentAuthenticatorOperation: function () {},

    hasPasskeySupport: function () {
      return Boolean(window.PublicKeyCredential);
    },

    isUserVerifyingPlatformAuthenticatorAvailable: function () {
      if (!window.PublicKeyCredential) return Promise.resolve(undefined);
      return window.PublicKeyCredential
        .isUserVerifyingPlatformAuthenticatorAvailable()
        .catch(function () { return undefined; });
    },

    isConditionalMediationAvailable: function () {
      if (!window.PublicKeyCredential) return Promise.resolve(undefined);
      return window.PublicKeyCredential
        .isConditionalMediationAvailable()
        .catch(function () { return undefined; });
    },
  };
})();
