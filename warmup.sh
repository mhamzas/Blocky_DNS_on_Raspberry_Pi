#!/bin/bash

# --- CONFIGURATION ---
DNS_SERVER="127.0.0.1" # Query local Blocky instance
DELAY=0.05             # 50ms between queries

# --- DOMAIN LISTS ---

# 1. The "Daily Kiwi"
NZ_ESSENTIALS=(
    "stuff.co.nz"
    "nzherald.co.nz"
    "rnz.co.nz"
    "1news.co.nz"
    "metservice.com"
    "geonet.org.nz"
    "govt.nz"
    "aucklandcouncil.govt.nz"
    "nzpost.co.nz"
    "ird.govt.nz"
    "realme.govt.nz"
)

# 2. Google Services
GOOGLE_SERVICES=(
    "google.com"
    "google.co.nz"
    "gmail.com"
    "drive.google.com"
    "docs.google.com"
    "calendar.google.com"
    "meet.google.com"
    "maps.google.com"        # FIXED: Removed http/path
    "googleusercontent.com"  # FIXED: Added root domain
)

# 3. The "Shopper"
NZ_SHOPPING=(
    "trademe.co.nz"
    "paknsave.co.nz"
    "woolworths.co.nz"
    "thewarehouse.co.nz"
    "kmart.co.nz"
    "bunnings.co.nz"
    "mitre10.co.nz"
    "pbtech.co.nz"
    "mightyape.co.nz"
    "pricespy.co.nz"
)

# 4. The "Financials"
NZ_FINANCE=(
    "anz.co.nz"
    "asb.co.nz"
    "bnz.co.nz"
    "kiwibank.co.nz"
    "westpac.co.nz"
    "paypal.com"
)

# 5. The "Social Addict"
SOCIALS=(
    "facebook.com"
    "m.facebook.com"
    "instagram.com"
    "tiktok.com"
    "snapchat.com"
    "pinterest.com"
    "reddit.com"
    "linkedin.com"
    "whatsapp.net"
    "messenger.com"
    "twitter.com"
    "x.com"
)

# 6. The "Streamer"
STREAMING=(
    "youtube.com"
    "googlevideo.com"
    "netflix.com"
    "disneyplus.com"
    "tvnz.co.nz"
    "threenow.co.nz"
    "neon.co.nz"
    "skysportnow.co.nz"
    "spotify.com"  # FIXED: Removed http/path
    "apple.com"
)

# 7. CDN & Assets
CDN_SUBDOMAINS=(
    "www.youtube.com"
    "i.ytimg.com"
    "static.xx.fbcdn.net"
    "scontent.cdninstagram.com"
    "video.twimg.com"
    "platform.twitter.com"
    "i.scdn.co"
    "nflxvideo.net"
    "ssl.gstatic.com"
    "ajax.googleapis.com"
)

# 8. The "Architect"
WORK=(
    "login.salesforce.com"
    "test.salesforce.com"
    "force.com"
    "lightning.force.com"
    "trailhead.salesforce.com"
    "linkedin.com"
    "github.com"
    "docker.com"
    "stackoverflow.com"
    "pakdreamin.com"
    "kangaroo.pk"
    "mhamzas.com"
)

# --- EXECUTION LOOP ---
ALL_DOMAINS=("${NZ_ESSENTIALS[@]}" "${NZ_SHOPPING[@]}" "${NZ_FINANCE[@]}" "${SOCIALS[@]}" "${STREAMING[@]}" "${WORK[@]}" "${CDN_SUBDOMAINS[@]}" "${GOOGLE_SERVICES[@]}")
TOTAL=${#ALL_DOMAINS[@]}
CURRENT=0

echo "🚀 Starting Cache Warmup: Kiwi Edition"
echo "🎯 Target: $DNS_SERVER"
echo "📦 Total Domains: $TOTAL"
echo "⏰ Started at: $(date '+%Y-%m-%d %H:%M:%S')"
echo "---------------------------------------------------"

# START TIMER (FIXED)
START_TIME=$(date +%s)

# Wait for Blocky Readiness
echo "⏳ Waiting for Blocky to be ready..."
for i in {1..30}; do
    if dig @$DNS_SERVER google.com +short > /dev/null 2>&1; then
        echo "✅ Blocky is ready!"
        break
    fi
    echo -ne "   Attempt $i/30...\r"
    sleep 2
done

# Final check
if ! dig @$DNS_SERVER google.com +short > /dev/null 2>&1; then
    echo "❌ ERROR: Blocky is not responding. Exiting."
    exit 1
fi

# --- Actual Work ---
for domain in "${ALL_DOMAINS[@]}"; do
    ((CURRENT++))
    
    # Query both IPv4 (A) and IPv6 (AAAA)
    dig @$DNS_SERVER "$domain" A +short > /dev/null 2>&1
    dig @$DNS_SERVER "$domain" AAAA +short > /dev/null 2>&1
    
    PERCENT=$(( 100 * CURRENT / TOTAL ))
    # Clean output formatting
    echo -ne "🔥 Warming up: [$CURRENT/$TOTAL] ($PERCENT%) - $domain                  \r"
    sleep $DELAY
done

# End Timer and Report
END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

echo ""
echo "---------------------------------------------------"
echo "✅ Warmup Complete! Your cache is hot."
echo "⏱️  Duration: ${DURATION}s"
echo "📊 Warmed up $TOTAL domains ($(( TOTAL * 2 )) records with IPv6)"
