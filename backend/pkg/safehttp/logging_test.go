package safehttp

import (
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestAccessToken(t *testing.T) {
	for _, tc := range []struct{ name, authorization, want string }{
		{"prefers_bearer_header", "Bearer header-token", "header-token"},
		{"falls_back_to_query", "Basic credentials", "query-token"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			request := httptest.NewRequest("GET", "/?t=query-token", nil)
			request.Header.Set("Authorization", tc.authorization)
			context, _ := gin.CreateTestContext(httptest.NewRecorder())
			context.Request = request
			if token := AccessToken(context); token != tc.want {
				t.Fatalf("got token %q, want %q", token, tc.want)
			}
		})
	}
}

func TestFormatRequestLogOmitsQueryCredentials(t *testing.T) {
	request := httptest.NewRequest("GET", "/api/tabs/19?t=secret-token&m=member-secret", nil)
	line := FormatRequestLog(gin.LogFormatterParams{
		Request:    request,
		ClientIP:   "127.0.0.1",
		Method:     request.Method,
		StatusCode: 200,
	})
	if strings.Contains(line, "secret-token") || strings.Contains(line, "member-secret") {
		t.Fatalf("request log exposed query credentials: %q", line)
	}
	if !strings.Contains(line, "/api/tabs/19") {
		t.Fatalf("request path missing from log line: %q", line)
	}
}
