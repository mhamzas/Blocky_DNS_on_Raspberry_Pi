#!/bin/bash
# Wait 30s for Docker to fully start Blocky
sleep 30

# The "Must-Have" List for an NZ Household
domains=(
  "google.co.nz"
  "google.com"
  "youtube.com"
  "facebook.com"
  "instagram.com"
  "netflix.com"
  "stuff.co.nz"
  "nzherald.co.nz"
  "trademe.co.nz"
  "anz.co.nz"
  "asb.co.nz"
  "salesforce.com"
)

echo "Starting Cache Warmup..."
for domain in "${domains[@]}"; do
  # Query the local Blocky instance quietly
  dig @localhost "$domain" +short > /dev/null 2>&1
  # Add a tiny delay to be gentle on the CPU
  sleep 0.2
done
echo "Cache Warmup Complete!"
