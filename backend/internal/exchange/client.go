package exchange

import (
	"backend/pkg/models"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"time"
)

const defaultBaseURL = "https://api.frankfurter.dev/v2"
const defaultFallbackBaseURL = "https://open.er-api.com/v6"

type cachedQuote struct {
	quote     models.ExchangeRateQuote
	expiresAt time.Time
}

// Client reads daily reference rates from Frankfurter v2 with an automatic
// fallback to open.er-api.com for non-ECB currencies (e.g. VND, TWD, ARS).
type Client struct {
	baseURL         string
	fallbackBaseURL string
	http            *http.Client
	now             func() time.Time
	mu              sync.Mutex
	cache           map[string]cachedQuote
}

func NewClient(baseURL string) *Client {
	trimmed := strings.TrimRight(strings.TrimSpace(baseURL), "/")
	fallback := ""
	if trimmed == "" {
		trimmed = defaultBaseURL
		fallback = defaultFallbackBaseURL
	}
	return &Client{
		baseURL:         trimmed,
		fallbackBaseURL: fallback,
		http:            &http.Client{Timeout: 4 * time.Second},
		now:             time.Now,
		cache:           make(map[string]cachedQuote),
	}
}

func (c *Client) LatestUSD(ctx context.Context, currency string) (models.ExchangeRateQuote, error) {
	return c.LatestRate(ctx, currency, "USD")
}

func (c *Client) LatestRate(ctx context.Context, base, quoteCurrency string) (models.ExchangeRateQuote, error) {
	base = strings.ToUpper(strings.TrimSpace(base))
	quoteCurrency = strings.ToUpper(strings.TrimSpace(quoteCurrency))
	now := c.now().UTC()
	if base == "" {
		base = "USD"
	}
	if quoteCurrency == "" {
		quoteCurrency = "USD"
	}
	if base == quoteCurrency {
		return models.ExchangeRateQuote{
			Base:   base,
			Quote:  quoteCurrency,
			Rate:   1,
			Date:   now.Format("2006-01-02"),
			Source: "same-currency",
		}, nil
	}

	cacheKey := base + ":" + quoteCurrency
	c.mu.Lock()
	if hit, ok := c.cache[cacheKey]; ok && now.Before(hit.expiresAt) {
		c.mu.Unlock()
		return hit.quote, nil
	}
	c.mu.Unlock()

	var lastErr error
	var primaryStatus int
	for attempt := 0; attempt < 2; attempt++ {
		quote, retry, statusCode, err := c.fetch(ctx, base, quoteCurrency)
		primaryStatus = statusCode
		if err == nil {
			c.storeCache(cacheKey, quote, now)
			return quote, nil
		}
		lastErr = err
		if !retry || attempt == 1 {
			break
		}
		select {
		case <-ctx.Done():
			return models.ExchangeRateQuote{}, ctx.Err()
		case <-time.After(100 * time.Millisecond):
		}
	}

	if c.fallbackBaseURL != "" && (primaryStatus == http.StatusNotFound || primaryStatus == http.StatusUnprocessableEntity) {
		if quote, err := c.fetchFallback(ctx, base, quoteCurrency, now); err == nil {
			c.storeCache(cacheKey, quote, now)
			return quote, nil
		}
	}

	return models.ExchangeRateQuote{}, lastErr
}

func (c *Client) storeCache(cacheKey string, quote models.ExchangeRateQuote, now time.Time) {
	nextMidnight := time.Date(now.Year(), now.Month(), now.Day()+1, 0, 0, 0, 0, time.UTC)
	c.mu.Lock()
	c.cache[cacheKey] = cachedQuote{quote: quote, expiresAt: nextMidnight}
	c.mu.Unlock()
}

func (c *Client) fetch(ctx context.Context, base, quoteCurrency string) (models.ExchangeRateQuote, bool, int, error) {
	endpoint := fmt.Sprintf("%s/rate/%s/%s", c.baseURL, url.PathEscape(base), url.PathEscape(quoteCurrency))
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return models.ExchangeRateQuote{}, false, 0, err
	}
	req.Header.Set("Accept", "application/json")

	resp, err := c.http.Do(req)
	if err != nil {
		return models.ExchangeRateQuote{}, true, 0, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		retry := resp.StatusCode == http.StatusTooManyRequests || resp.StatusCode >= 500
		return models.ExchangeRateQuote{}, retry, resp.StatusCode, fmt.Errorf("exchange provider returned HTTP %d", resp.StatusCode)
	}

	var quote models.ExchangeRateQuote
	decoder := json.NewDecoder(io.LimitReader(resp.Body, 64<<10))
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(&quote); err != nil {
		return models.ExchangeRateQuote{}, false, resp.StatusCode, err
	}
	if quote.Base != base || quote.Quote != quoteCurrency || quote.Date == "" || quote.Rate <= 0 || math.IsNaN(quote.Rate) || math.IsInf(quote.Rate, 0) {
		return models.ExchangeRateQuote{}, false, resp.StatusCode, errors.New("exchange provider returned an invalid quote")
	}
	if _, err := time.Parse("2006-01-02", quote.Date); err != nil {
		return models.ExchangeRateQuote{}, false, resp.StatusCode, errors.New("exchange provider returned an invalid rate date")
	}
	quote.Source = "frankfurter-v2-blended"
	return quote, false, resp.StatusCode, nil
}

func (c *Client) fetchFallback(ctx context.Context, base, quoteCurrency string, now time.Time) (models.ExchangeRateQuote, error) {
	endpoint := fmt.Sprintf("%s/latest/%s", strings.TrimRight(c.fallbackBaseURL, "/"), url.PathEscape(base))
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return models.ExchangeRateQuote{}, err
	}
	req.Header.Set("Accept", "application/json")

	resp, err := c.http.Do(req)
	if err != nil {
		return models.ExchangeRateQuote{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return models.ExchangeRateQuote{}, fmt.Errorf("fallback exchange provider returned HTTP %d", resp.StatusCode)
	}

	var payload struct {
		Result   string             `json:"result"`
		BaseCode string             `json:"base_code"`
		Rates    map[string]float64 `json:"rates"`
	}
	if err := json.NewDecoder(io.LimitReader(resp.Body, 256<<10)).Decode(&payload); err != nil {
		return models.ExchangeRateQuote{}, err
	}
	rate := payload.Rates[quoteCurrency]
	if payload.Result != "success" || payload.BaseCode != base || rate <= 0 || math.IsNaN(rate) || math.IsInf(rate, 0) {
		return models.ExchangeRateQuote{}, errors.New("fallback exchange provider returned an invalid quote")
	}
	return models.ExchangeRateQuote{
		Base:   base,
		Quote:  quoteCurrency,
		Rate:   rate,
		Date:   now.Format("2006-01-02"),
		Source: "open-er-api",
	}, nil
}
