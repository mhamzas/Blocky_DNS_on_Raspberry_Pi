#!/bin/bash

# Blocky Domain Manager - Add/Remove/List domains with instant refresh
# Usage: blocky-add -a <add|remove|list> -t <white|block> -d <domain> [-c <comment>]

# --- CONFIGURATION ---
LIST_DIR="$HOME/blocky-dns/lists"
API_URL="http://localhost:4000/api/blocking/refresh"

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

# --- USAGE ---
usage() {
    echo "Blocky Domain Manager"
    echo ""
    echo "Usage: $0 -a <action> -t <type> -d <domain> [-c <comment>]"
    echo ""
    echo "Actions:"
    echo "  -a  add (default)    Add domain to list"
    echo "      remove (rm)      Remove domain from list"
    echo "      list (ls)        View list contents"
    echo ""
    echo "Types:"
    echo "  -t  whitelist (white)  Allow domain (bypass blocking)"
    echo "      block (black)      Block domain explicitly"
    echo ""
    echo "Options:"
    echo "  -d  domain            Domain name (e.g., google.com)"
    echo "  -c  comment           Optional note (add only)"
    echo ""
    echo "Examples:"
    echo "  $0 -t white -d googleadservices.com -c 'Google Shopping'"
    echo "  $0 -a rm -t white -d old-domain.com"
    echo "  $0 -a list -t white"
    exit 1
}

# --- PARSE ARGUMENTS ---
ACTION="add"
TYPE=""
DOMAIN=""
COMMENT=""

while getopts ":a:t:d:c:" opt; do
  case ${opt} in
    a) ACTION=${OPTARG} ;;
    t) TYPE=${OPTARG} ;;
    d) DOMAIN=${OPTARG} ;;
    c) COMMENT=${OPTARG} ;;
    *) usage ;;
  esac
done

# --- DETERMINE TARGET FILE ---
if [[ "$TYPE" == "whitelist" || "$TYPE" == "white" ]]; then
    TARGET_FILE="$LIST_DIR/whitelist.txt"
    ACTION_NAME="whitelisted"
elif [[ "$TYPE" == "block" || "$TYPE" == "black" ]]; then
    TARGET_FILE="$LIST_DIR/blacklist.txt"
    ACTION_NAME="blocked"
elif [[ -z "$TYPE" && "$ACTION" != "list" ]]; then
    echo -e "${RED}❌ Error: Type (-t) is required.${NC}"
    usage
fi

# --- ACTION: LIST ---
if [[ "$ACTION" == "list" || "$ACTION" == "ls" ]]; then
    if [ -z "$TYPE" ]; then
        echo -e "${YELLOW}📋 Whitelist:${NC}"
        cat "$LIST_DIR/whitelist.txt" 2>/dev/null || echo "  (empty)"
        echo ""
        echo -e "${YELLOW}📋 Blocklist:${NC}"
        cat "$LIST_DIR/blacklist.txt" 2>/dev/null || echo "  (empty)"
    else
        echo -e "${YELLOW}📋 ${TYPE^} list:${NC}"
        cat "$TARGET_FILE" 2>/dev/null || echo "  (empty)"
    fi
    exit 0
fi

# --- VALIDATION FOR ADD/REMOVE ---
if [ -z "$DOMAIN" ]; then
    echo -e "${RED}❌ Error: Domain (-d) is required.${NC}"
    usage
fi

# Basic domain validation
if ! echo "$DOMAIN" | grep -Eq '^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*\.[a-zA-Z]{2,}$'; then
    echo -e "${RED}❌ Error: '$DOMAIN' doesn't look like a valid domain.${NC}"
    echo "   Example: google.com, sub.example.co.nz"
    exit 1
fi

# --- ACTION: REMOVE ---
if [[ "$ACTION" == "remove" || "$ACTION" == "rm" ]]; then
    if ! grep -Fq "$DOMAIN" "$TARGET_FILE" 2>/dev/null; then
        echo -e "${YELLOW}⚠️  Domain '$DOMAIN' not found in $TYPE list.${NC}"
        exit 0
    fi
    
    sed -i.bak "/^$DOMAIN\s*\(#.*\)\?$/d" "$TARGET_FILE"
    
    echo "🔄 Removing $DOMAIN from $TYPE list..."
    RESPONSE_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$API_URL")
    
    if [ "$RESPONSE_CODE" -eq 200 ] || [ "$RESPONSE_CODE" -eq 204 ]; then
        echo -e "${GREEN}✅ Success! $DOMAIN has been removed.${NC}"
    else
        echo -e "${RED}❌ Removed from file, but API refresh failed (HTTP $RESPONSE_CODE).${NC}"
    fi
    exit 0
fi

# --- ACTION: ADD ---
if ! grep -Fxq "$DOMAIN" "$TARGET_FILE" 2>/dev/null; then
    if [ -n "$COMMENT" ]; then
        echo "$DOMAIN  # $COMMENT" >> "$TARGET_FILE"
    else
        echo "$DOMAIN" >> "$TARGET_FILE"
    fi
    
    echo "🔄 Adding $DOMAIN to $TYPE list..."
    RESPONSE_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$API_URL")
    
    if [ "$RESPONSE_CODE" -eq 200 ] || [ "$RESPONSE_CODE" -eq 204 ]; then
        echo -e "${GREEN}✅ Success! $DOMAIN has been $ACTION_NAME.${NC}"
    else
        echo -e "${RED}❌ Saved to file, but API refresh failed (HTTP $RESPONSE_CODE).${NC}"
    fi
else
    echo -e "${YELLOW}⚠️  Domain '$DOMAIN' is already in the $TYPE list.${NC}"
fi
