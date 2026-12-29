package currency

import (
	"backend/internal/exchange"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
)

type Handler struct {
	client *exchange.Client
}

func NewHandler(client *exchange.Client) *Handler {
	return &Handler{client: client}
}

func (h *Handler) GetRate(c *gin.Context) {
	from := strings.ToUpper(strings.TrimSpace(c.Query("from")))
	to := strings.ToUpper(strings.TrimSpace(c.Query("to")))
	if len(from) != 3 || len(to) != 3 {
		c.JSON(400, gin.H{"error": "currency codes must be ISO 4217 codes"})
		return
	}
	if h.client == nil {
		c.JSON(503, gin.H{"error": "exchange rates are temporarily unavailable"})
		return
	}
	quote, err := h.client.LatestRate(c.Request.Context(), from, to)
	if err != nil {
		c.JSON(503, gin.H{"error": "exchange rates are temporarily unavailable"})
		return
	}
	c.JSON(200, gin.H{
		"from":       quote.Base,
		"to":         quote.Quote,
		"rate":       quote.Rate,
		"source":     quote.Source,
		"updated_at": time.Now().UTC(),
	})
}
