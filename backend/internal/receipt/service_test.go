package receipt

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"reflect"
	"strings"
	"testing"
)

func TestParseResponseText(t *testing.T) {
	f := func(v float64) *float64 { return &v }
	for _, tc := range []struct {
		name  string
		input string
		want  *ParsedReceipt // nil means the text must be rejected
	}{
		{"clean_json", `{
		"vendor": "Walmart",
		"items": [
			{"name": "Milk", "price": 3.99, "quantity": 1},
			{"name": "Bread", "price": 2.49, "quantity": 2}
		],
		"subtotal": 8.97,
		"tax": 0.72,
		"total": 9.69
	}`, &ParsedReceipt{Vendor: "Walmart", Items: []ParsedItem{{Name: "Milk", Price: 3.99, Quantity: 1}, {Name: "Bread", Price: 2.49, Quantity: 2}}, Subtotal: f(8.97), Tax: f(0.72), Total: f(9.69)}},
		{"markdown_fences", "```json\n{\"vendor\": \"Target\", \"items\": [{\"name\": \"Socks\", \"price\": 5.99}], \"total\": 6.47}\n```",
			&ParsedReceipt{Vendor: "Target", Items: []ParsedItem{{Name: "Socks", Price: 5.99}}, Total: f(6.47)}},
		// Absent items decode as an empty slice, never nil.
		{"empty_items", `{"vendor": "Unknown", "total": 5.00}`, &ParsedReceipt{Vendor: "Unknown", Items: []ParsedItem{}, Total: f(5)}},
		{"invalid_json", "This is not JSON at all", nil},
		{"negative_price", `{"items": [{"name": "Coffee", "price": 4.50}, {"name": "Discount", "price": -1.00}], "total": 3.50}`,
			&ParsedReceipt{Items: []ParsedItem{{Name: "Coffee", Price: 4.5}, {Name: "Discount", Price: -1}}, Total: f(3.5)}},
		{"restaurant_receipt", `{
		"vendor": "Olive Garden",
		"items": [
			{"name": "Chicken Alfredo", "price": 18.99},
			{"name": "House Salad", "price": 8.49},
			{"name": "Iced Tea", "price": 3.29}
		],
		"subtotal": 30.77,
		"tax": 2.46,
		"tip": 6.15,
		"total": 39.38
	}`, &ParsedReceipt{Vendor: "Olive Garden", Items: []ParsedItem{{Name: "Chicken Alfredo", Price: 18.99}, {Name: "House Salad", Price: 8.49}, {Name: "Iced Tea", Price: 3.29}}, Subtotal: f(30.77), Tax: f(2.46), Tip: f(6.15), Total: f(39.38)}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			receipt, err := parseResponseText(tc.input)
			if tc.want == nil {
				if err == nil {
					t.Fatalf("expected an error, got %+v", receipt)
				}
				return
			}
			if err != nil || !reflect.DeepEqual(receipt, tc.want) {
				t.Fatalf("got %+v err=%v want %+v", receipt, err, tc.want)
			}
		})
	}
}

type roundTripFunc func(*http.Request) (*http.Response, error)

func (f roundTripFunc) RoundTrip(request *http.Request) (*http.Response, error) {
	return f(request)
}

func TestServiceParse_MockAnthropic(t *testing.T) {
	receiptJSON, _ := json.Marshal(map[string]any{
		"vendor": "Test Store", "currency_code": "USD", "currency_symbol": "$",
		"currency_confidence": 0.99,
		"items":               []map[string]any{{"name": "Widget", "price": 9.99, "quantity": 1}},
		"subtotal":            9.99, "tax": 0.8, "tip": nil, "total": 10.79,
	})

	client := &http.Client{Transport: roundTripFunc(func(httpReq *http.Request) (*http.Response, error) {
		if httpReq.URL.String() != anthropicEndpoint {
			t.Errorf("request URL = %q, want %q", httpReq.URL, anthropicEndpoint)
		}
		if httpReq.Header.Get("x-api-key") != "test-key" {
			t.Errorf("x-api-key = %q, want test-key", httpReq.Header.Get("x-api-key"))
		}
		if httpReq.Header.Get("anthropic-version") != anthropicVersion {
			t.Errorf("anthropic-version = %q, want %q", httpReq.Header.Get("anthropic-version"), anthropicVersion)
		}
		var request messagesRequest
		if err := json.NewDecoder(httpReq.Body).Decode(&request); err != nil {
			t.Errorf("decode request: %v", err)
			return nil, err
		}
		if request.Model != "claude-sonnet-5-5" {
			t.Errorf("model = %q, want claude-sonnet-5-5", request.Model)
		}
		if request.OutputConfig.Format.Type != "json_schema" {
			t.Errorf("output format = %q, want json_schema", request.OutputConfig.Format.Type)
		}
		if len(request.Messages) != 1 || len(request.Messages[0].Content) != 2 {
			t.Errorf("unexpected message content: %#v", request.Messages)
		} else {
			image := request.Messages[0].Content[0]
			if image.Type != "image" || image.Source == nil || image.Source.MediaType != "image/jpeg" {
				t.Errorf("unexpected image content: %#v", image)
			}
			prompt := request.Messages[0].Content[1].Text
			if !strings.Contains(prompt, "do not expand abbreviations") {
				t.Errorf("request did not include conservative naming guidance")
			}
			if !strings.Contains(prompt, `"2 Well Gin" followed by "Diet Coke"`) || !strings.Contains(prompt, "clearly legible handwritten values") {
				t.Errorf("request did not include multi-line item and handwritten total guidance")
			}
		}
		if request.OutputConfig.Format.Schema["additionalProperties"] != false {
			t.Errorf("root schema must reject additional properties")
		}
		responseBody, err := json.Marshal(messagesResponse{
			Content: []struct {
				Type string `json:"type"`
				Text string `json:"text"`
			}{{Type: "text", Text: string(receiptJSON)}},
		})
		if err != nil {
			return nil, err
		}
		return &http.Response{
			StatusCode: http.StatusOK,
			Header:     make(http.Header),
			Body:       io.NopCloser(strings.NewReader(string(responseBody))),
			Request:    httpReq,
		}, nil
	})}

	svc := &Service{apiKey: "test-key", httpClient: client}
	result, err := svc.Parse(context.Background(), []byte("fake-image-data"), "image/jpeg")
	if err != nil {
		t.Fatalf("Parse returned error: %v", err)
	}
	if result.Vendor != "Test Store" || len(result.Items) != 1 || result.Items[0].Name != "Widget" {
		t.Fatalf("unexpected parsed receipt: %#v", result)
	}
	if result.Total == nil || *result.Total != 10.79 {
		t.Errorf("total = %v, want 10.79", result.Total)
	}
}

func TestReceiptOutputSchemaHasExpectedReceiptFields(t *testing.T) {
	properties, ok := receiptOutputSchema["properties"].(map[string]any)
	if !ok {
		t.Fatal("receipt output schema properties are missing")
	}
	for _, field := range []string{"vendor", "currency_code", "currency_symbol", "currency_confidence", "items", "subtotal", "tax", "tip", "total"} {
		if _, exists := properties[field]; !exists {
			t.Errorf("schema is missing %q", field)
		}
	}
}
