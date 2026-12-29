package currency

import (
	"backend/internal/exchange"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestGetRate(t *testing.T) {
	gin.SetMode(gin.TestMode)

	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/rate/USD/CHF" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"base":"USD","quote":"CHF","date":"2026-12-29","rate":0.88}`))
	}))
	defer upstream.Close()

	h := NewHandler(exchange.NewClient(upstream.URL))
	r := gin.New()
	r.GET("/api/currency/rate", h.GetRate)

	t.Run("valid pair", func(t *testing.T) {
		rec := httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodGet, "/api/currency/rate?from=usd&to=chf", nil)
		r.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		var body struct {
			From   string  `json:"from"`
			To     string  `json:"to"`
			Rate   float64 `json:"rate"`
			Source string  `json:"source"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatalf("invalid json: %v", err)
		}
		if body.From != "USD" || body.To != "CHF" || body.Rate != 0.88 {
			t.Fatalf("unexpected body: %+v", body)
		}
	})

	t.Run("same currency", func(t *testing.T) {
		rec := httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodGet, "/api/currency/rate?from=JPY&to=JPY", nil)
		r.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d", rec.Code)
		}
	})

	t.Run("invalid currency code", func(t *testing.T) {
		rec := httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodGet, "/api/currency/rate?from=US&to=CHF", nil)
		r.ServeHTTP(rec, req)
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("expected 400, got %d", rec.Code)
		}
	})
}
