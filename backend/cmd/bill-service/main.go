package main

import (
	"backend/internal/bill"
	"backend/internal/currency"
	"backend/internal/exchange"
	"backend/internal/receipt"
	"backend/internal/tab"
	"backend/internal/versionpolicy"
	"backend/pkg/database"
	"backend/pkg/safehttp"
	"fmt"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

var db *gorm.DB

func main() {
	var err error
	db, err = database.InitDB()
	if err != nil {
		log.Fatal(err)
	}
	repo := bill.NewBillRepository(db)
	service := bill.NewBillService(repo, exchange.NewClient(""))
	rateService := currency.NewService()
	handler := bill.NewBillHandler(service, rateService)

	tabRepo := tab.NewTabRepository(db)
	tabService := tab.NewTabService(tabRepo)
	tabHandler := tab.NewTabHandler(tabService, service)
	currencyHandler := currency.NewHandler(rateService)

	// Background TTL cleanup keeps Neon storage minimal with zero manual ops.
	go func() {
		ticker := time.NewTicker(6 * time.Hour)
		defer ticker.Stop()
		if err := database.PurgeExpiredRecords(db); err != nil {
			log.Printf("[ttl] initial purge failed: %v", err)
		}
		for range ticker.C {
			if err := database.PurgeExpiredRecords(db); err != nil {
				log.Printf("[ttl] periodic purge failed: %v", err)
			}
		}
	}()

	// Receipt parsing (optional — degrades gracefully if ANTHROPIC_API_KEY is not set)
	var receiptHandler *receipt.Handler
	if receiptService, err := receipt.NewService(); err != nil {
		fmt.Printf("Receipt parsing disabled: %v\n", err)
	} else {
		receiptHandler = receipt.NewHandler(receiptService)
	}

	r := gin.New()
	trustedProxies := []string{"10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "127.0.0.1", "::1"}
	if raw := strings.TrimSpace(os.Getenv("TRUSTED_PROXIES")); raw != "" {
		trustedProxies = nil
		for _, p := range strings.Split(raw, ",") {
			if trimmed := strings.TrimSpace(p); trimmed != "" {
				trustedProxies = append(trustedProxies, trimmed)
			}
		}
	}
	if err := r.SetTrustedProxies(trustedProxies); err != nil {
		log.Fatalf("invalid TRUSTED_PROXIES: %v", err)
	}
	r.Use(safehttp.RequestLogger(), gin.Recovery())

	// Security headers
	r.Use(func(c *gin.Context) {
		c.Header("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
		c.Header("X-Content-Type-Options", "nosniff")
		c.Header("X-Frame-Options", "DENY")
		c.Header("Referrer-Policy", "strict-origin-when-cross-origin")
		c.Next()
	})

	// CORS — restrict to allowed origins
	origins := []string{"https://billingtonapp.vercel.app"}
	if extra := os.Getenv("CORS_ORIGINS"); extra != "" {
		for _, o := range strings.Split(extra, ",") {
			if trimmed := strings.TrimSpace(o); trimmed != "" {
				origins = append(origins, trimmed)
			}
		}
	}
	r.Use(cors.New(cors.Config{
		AllowOrigins:  origins,
		AllowMethods:  []string{"GET", "POST", "PATCH", "PUT", "DELETE", "OPTIONS"},
		AllowHeaders:  []string{"Origin", "Content-Type", "Accept", "Authorization", "X-Member-Token"},
		ExposeHeaders: []string{"Content-Length"},
	}))
	r.GET("/health", getHealth)
	r.GET("/api/app/version-policy", versionpolicy.Handler())
	r.GET("/api/currency/rate", currencyHandler.GetRate)
	r.GET("/api/bills/:id", handler.GetBill)
	r.POST("/api/bills", handler.CreateBill)
	r.DELETE("/api/bills/:id", handler.DeleteBill)
	r.GET("/api/exchange-rates/:currency", handler.GetExchangeRate)
	r.PATCH("/api/bills/:id/shares/:shareId", handler.UpdatePersonSharePaid)
	r.PATCH("/api/bills/:id/items/:itemId/assignments", handler.UpdateLazyItemAssignments)
	r.PATCH("/api/bills/:id/assignments", handler.UpdateLazyItemAssignmentsBatch)
	r.POST("/api/bills/:id/items/:itemId/claim", handler.ToggleItemClaim)
	r.POST("/api/bills/:id/split-unclaimed", handler.SplitUnclaimed)
	r.POST("/api/tabs", tabHandler.CreateTab)
	r.GET("/api/tabs/:id", tabHandler.GetTab)
	r.DELETE("/api/tabs/:id", tabHandler.DeleteTab)
	r.POST("/api/tabs/:id/bills", tabHandler.AddBillToTab)
	r.PATCH("/api/tabs/:id/bills/:billId", tabHandler.UpdateBillInTab)
	r.DELETE("/api/tabs/:id/bills/:billId", tabHandler.RemoveBillFromTab)
	r.PATCH("/api/tabs/:id/bills/:billId/items/:itemId/assignments", tabHandler.UpdateBillItemAssignments)
	r.PATCH("/api/tabs/:id/bills/:billId/assignments", tabHandler.UpdateBillItemAssignmentsBatch)
	r.POST("/api/tabs/:id/bills/:billId/items/:itemId/claim", tabHandler.ToggleBillItemClaim)
	r.POST("/api/tabs/:id/bills/:billId/split-unclaimed", tabHandler.SplitBillUnclaimed)
	r.PATCH("/api/tabs/:id/bills/:billId/shares/:shareId/paid", tabHandler.UpdateBillPersonSharePaid)
	r.POST("/api/tabs/:id/payments", tabHandler.CreatePayment)
	r.DELETE("/api/tabs/:id/payments/:paymentId", tabHandler.DeletePayment)
	r.PATCH("/api/tabs/:id", tabHandler.UpdateTab)
	r.POST("/api/tabs/:id/finalize", tabHandler.FinalizeTab)
	r.GET("/api/tabs/:id/settlements", tabHandler.GetSettlements)
	r.PATCH("/api/tabs/:id/settlements/:settlementId", tabHandler.UpdateSettlement)
	r.POST("/api/tabs/:id/join", tabHandler.JoinTab)
	r.DELETE("/api/tabs/:id/members/me", tabHandler.LeaveTab)
	r.GET("/api/tabs/:id/members", tabHandler.GetMembers)

	if receiptHandler != nil {
		r.POST("/api/receipts/parse", receiptHandler.ParseReceipt)
	}

	port := strings.TrimSpace(os.Getenv("PORT"))
	if port == "" {
		port = "8080"
	}
	fmt.Printf("Bill service starting on :%s\n", port)
	log.Fatal(http.ListenAndServe(":"+port, r))
}

func getHealth(c *gin.Context) {
	// RENDER_GIT_COMMIT is injected by Render at runtime. Surfacing it lets a
	// deploy pipeline tell "the new revision is serving" apart from "the old
	// one is still up", which a bare status string cannot express.
	resp := gin.H{
		"status": "bill service - ok",
		"commit": os.Getenv("RENDER_GIT_COMMIT"),
	}
	if rev := os.Getenv("K_REVISION"); rev != "" {
		resp["revision"] = rev
	}
	c.JSON(http.StatusOK, resp)
}
