package versionpolicy

import (
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestHandlerPolicy(t *testing.T) {
	const capabilities = `{"capabilities":{"bill_creation_replay":{"key_format":"base64url-32","version":1},"participant_identity":{"version":2}},`
	for _, tc := range []struct{ name, minimum, store, want string }{
		{"returns_configured_policy_without_caching", "2.1.0", "https://store.example/billington", capabilities + `"minimum_supported_version":"2.1.0","store_url":"https://store.example/billington"}`},
		{"falls_back_for_invalid_minimum_version", "2.1", "", capabilities + `"minimum_supported_version":"2.0.3","store_url":"https://apps.apple.com/app/id6746379502"}`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			t.Setenv("MINIMUM_SUPPORTED_APP_VERSION", tc.minimum)
			t.Setenv("APP_STORE_URL", tc.store)
			gin.SetMode(gin.TestMode)
			router := gin.New()
			router.GET("/api/app/version-policy", Handler())
			response := httptest.NewRecorder()
			router.ServeHTTP(response, httptest.NewRequest("GET", "/api/app/version-policy", nil))
			if response.Code != 200 || response.Header().Get("Cache-Control") != "no-store" {
				t.Fatalf("expected an uncached 200, got %d %q", response.Code, response.Header().Get("Cache-Control"))
			}
			if got := response.Body.String(); got != tc.want {
				t.Fatalf("unexpected policy: %s", got)
			}
		})
	}
}
