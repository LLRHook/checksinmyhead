package tab

import (
	"backend/pkg/models"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func TestGetTabWithLookupAcceptsBearerAndShareQueryTokens(t *testing.T) {
	gin.SetMode(gin.TestMode)

	for _, test := range []struct {
		name   string
		path   string
		header string
	}{
		{name: "bearer header", header: "Bearer secret"},
		{name: "share query", path: "?t=secret"},
	} {
		t.Run(test.name, func(t *testing.T) {
			ctx, _ := gin.CreateTestContext(httptest.NewRecorder())
			ctx.Params = gin.Params{{Key: "id", Value: "42"}}
			ctx.Request = httptest.NewRequest("GET", "/tabs/42"+test.path, nil)
			ctx.Request.Header.Set("Authorization", test.header)

			lookupCalls := 0
			got := (&TabHandler{}).getTabWithLookup(ctx, func(id uint) (*models.Tab, error) {
				lookupCalls++
				if id != 42 {
					t.Fatalf("lookup id = %d, want 42", id)
				}
				return &models.Tab{ID: id, AccessToken: "secret"}, nil
			})

			if got == nil || got.ID != 42 || lookupCalls != 1 {
				t.Fatalf("lookup result = %v, calls = %d", got, lookupCalls)
			}
		})
	}
}

func TestGetTabWithLookupRejectsInvalidIDAndToken(t *testing.T) {
	gin.SetMode(gin.TestMode)

	for _, test := range []struct {
		name       string
		id         string
		token      string
		wantStatus int
	}{
		{name: "invalid id", id: "nope", token: "secret", wantStatus: 400},
		{name: "wrong token", id: "42", token: "wrong", wantStatus: 403},
	} {
		t.Run(test.name, func(t *testing.T) {
			recorder := httptest.NewRecorder()
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = gin.Params{{Key: "id", Value: test.id}}
			ctx.Request = httptest.NewRequest("GET", "/tabs/"+test.id+"?t="+test.token, nil)

			lookupCalls := 0
			got := (&TabHandler{}).getTabWithLookup(ctx, func(id uint) (*models.Tab, error) {
				lookupCalls++
				return &models.Tab{ID: id, AccessToken: "secret"}, nil
			})

			if got != nil || recorder.Code != test.wantStatus {
				t.Fatalf("result = %v, status = %d, want %d", got, recorder.Code, test.wantStatus)
			}
			if test.id == "nope" && lookupCalls != 0 {
				t.Fatalf("lookup called %d times for invalid ID", lookupCalls)
			}
		})
	}
}

type removeBillTestService struct {
	TabService
	finalized  bool
	removeErr  error
	removedTab uint
	removedID  uint
}

func (s *removeBillTestService) GetTabAuth(id uint) (*models.Tab, error) {
	return &models.Tab{ID: id, AccessToken: "secret", Finalized: s.finalized}, nil
}

func (s *removeBillTestService) RemoveBillFromTab(tabID uint, billID uint) error {
	s.removedTab = tabID
	s.removedID = billID
	return s.removeErr
}

func TestRemoveBillFromTabHandler(t *testing.T) {
	gin.SetMode(gin.TestMode)

	for _, test := range []struct {
		name       string
		finalized  bool
		removeErr  error
		wantStatus int
		wantCalled bool
	}{
		{name: "detaches bill", wantStatus: 200, wantCalled: true},
		{name: "allows detaching even if previously finalized", finalized: true, wantStatus: 200, wantCalled: true},
		{name: "returns 404 when missing", removeErr: gorm.ErrRecordNotFound, wantStatus: 404, wantCalled: true},
	} {
		t.Run(test.name, func(t *testing.T) {
			service := &removeBillTestService{finalized: test.finalized, removeErr: test.removeErr}
			recorder := httptest.NewRecorder()
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Params = gin.Params{{Key: "id", Value: "7"}, {Key: "billId", Value: "99"}}
			ctx.Request = httptest.NewRequest("DELETE", "/tabs/7/bills/99?t=secret", nil)

			NewTabHandler(service).RemoveBillFromTab(ctx)

			if recorder.Code != test.wantStatus {
				t.Fatalf("status = %d, want %d, body = %s", recorder.Code, test.wantStatus, recorder.Body.String())
			}
			called := service.removedID != 0
			if called != test.wantCalled {
				t.Fatalf("called = %t, want %t", called, test.wantCalled)
			}
		})
	}
}

func TestInlineTripBillCreationAndPaymentEndpoints(t *testing.T) {
	gin.SetMode(gin.TestMode)
	repo := newMockRepo()
	repo.tabs[1] = &models.Tab{ID: 1, Name: "Peru", DisplayCurrency: "USD", AccessToken: "tok"}
	svc := NewTabService(repo)
	handler := NewTabHandler(svc)
	router := gin.New()
	router.POST("/api/tabs/:id/bills", handler.AddBillToTab)
	router.POST("/api/tabs/:id/payments", handler.CreatePayment)
	router.DELETE("/api/tabs/:id/payments/:paymentId", handler.DeletePayment)
	router.DELETE("/api/tabs/:id", handler.DeleteTab)

	// Inline Uber with card_override_total, split_ways=3, and pre_assigned_names.
	uberBody := `{"name":"Uber to Airport","paid_by_name":"Gagan","currency_code":"PEN","total":150,"card_override_total":45,"split_ways":3,"pre_assigned_names":["Gagan","Alex"]}`
	rec := httptest.NewRecorder()
	req := httptest.NewRequest("POST", "/api/tabs/1/bills?t=tok", strings.NewReader(uberBody))
	req.Header.Set("Content-Type", "application/json")
	router.ServeHTTP(rec, req)
	if rec.Code != 201 {
		t.Fatalf("inline bill create status=%d body=%s", rec.Code, rec.Body.String())
	}
	if len(repo.tabs[1].Bills) != 1 || repo.tabs[1].Bills[0].Items[0].SplitWays != 3 || len(repo.tabs[1].Bills[0].Items[0].Assignments) != 2 {
		t.Fatalf("unexpected inline uber bill: %+v", repo.tabs[1].Bills)
	}
	repo.tabs[1].AccessToken = "tok"

	// Create payment.
	payRec := httptest.NewRecorder()
	payReq := httptest.NewRequest("POST", "/api/tabs/1/payments?t=tok", strings.NewReader(`{"from":"Alex","to":"Gagan","amount":15}`))
	payReq.Header.Set("Content-Type", "application/json")
	router.ServeHTTP(payRec, payReq)
	if payRec.Code != 201 || len(repo.tabs[1].Payments) != 1 {
		t.Fatalf("create payment status=%d body=%s", payRec.Code, payRec.Body.String())
	}
	repo.tabs[1].AccessToken = "tok"

	// Delete payment.
	delPayRec := httptest.NewRecorder()
	delPayReq := httptest.NewRequest("DELETE", "/api/tabs/1/payments/1?t=tok", nil)
	router.ServeHTTP(delPayRec, delPayReq)
	if delPayRec.Code != 200 || len(repo.tabs[1].Payments) != 0 {
		t.Fatalf("delete payment status=%d body=%s", delPayRec.Code, delPayRec.Body.String())
	}
	repo.tabs[1].AccessToken = "tok"

	// Delete tab.
	delTabRec := httptest.NewRecorder()
	delTabReq := httptest.NewRequest("DELETE", "/api/tabs/1?t=tok", nil)
	router.ServeHTTP(delTabRec, delTabReq)
	if delTabRec.Code != 200 || repo.deletedTabID != 1 {
		t.Fatalf("delete tab status=%d body=%s", delTabRec.Code, delTabRec.Body.String())
	}
}
