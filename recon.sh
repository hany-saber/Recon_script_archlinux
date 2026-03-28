#!/bin/bash
	
# ===============================
	# Advanced Bug Bounty Recon v3
	# ===============================
	
	domain=$1
	
	if [ -z "$domain" ]; then
	    echo "Usage: ./recon-v3.sh domain.com"
	    exit 1
	fi
	
	echo "[+] Starting advanced recon for $domain"
	
	mkdir -p targets/$domain
	cd targets/$domain || exit
	
	# ---------------------------------------
	echo "[+] Subdomain Enumeration"
	
	subfinder -d $domain -silent > subs.txt
	amass enum -passive -d $domain >> subs.txt
	assetfinder --subs-only $domain >> subs.txt

sort -u subs.txt -o subs.txt

echo "[+] Subdomains:"
wc -l subs.txt

# ---------------------------------------
echo "[+] Subdomain Permutation"

cat subs.txt | dnsgen - > permuted.txt
cat permuted.txt | dnsx -silent >> subs.txt

sort -u subs.txt -o subs.txt

echo "[+] Subdomains after permutation:"
wc -l subs.txt

# ---------------------------------------
echo "[+] Checking Live Hosts"

httpx -l subs.txt \
-silent \
-status-code \
-title \
-tech-detect \
-ip \
-o live.txt

echo "[+] Live hosts:"
wc -l live.txt

# ---------------------------------------
echo "[+] Taking Screenshots"

httpx -l subs.txt \
-silent \
-screenshot \
-screenshot-dir screenshots

# ---------------------------------------
echo "[+] Historical URL Collection"

cat subs.txt | waybackurls > urls.txt
gau $domain >> urls.txt

sort -u urls.txt -o urls.txt

echo "[+] URLs collected:"
wc -l urls.txt

# ---------------------------------------
echo "[+] Crawling Hosts"

katana -list subs.txt -silent -o crawl.txt

cat crawl.txt >> urls.txt
sort -u urls.txt -o urls.txt

# ---------------------------------------
echo "[+] Extracting JavaScript Files"

grep "\.js" urls.txt > js.txt

echo "[+] JS files:"
wc -l js.txt

# ---------------------------------------
echo "[+] Extracting Endpoints from JS"

cat js.txt | xargs -I % curl -s % | \
grep -Eo "(https?://[^\"']+|/api/[a-zA-Z0-9_/.-]+)" \
>> js-endpoints.txt

sort -u js-endpoints.txt -o js-endpoints.txt

echo "[+] JS endpoints:"
wc -l js-endpoints.txt

# ---------------------------------------
echo "[+] Extracting API Endpoints"

grep -Ei "api|v1|v2|v3|graphql|internal|admin" urls.txt > api.txt

echo "[+] API endpoints:"
wc -l api.txt

# ---------------------------------------
echo "[+] Extracting Parameters"

grep "=" urls.txt | \
sed 's/=.*/=/' | \
sort -u > params.txt

echo "[+] Parameters:"
wc -l params.txt

# ---------------------------------------
echo "[+] Building Fuzzable URLs"

grep "=" urls.txt | \
sed 's/=.*/=FUZZ/' | \
sort -u > fuzz.txt

echo "[+] Fuzzable URLs:"
wc -l fuzz.txt

# ---------------------------------------
echo "[+] Finding Possible IDOR Targets"

grep -Ei "/api/|/user|/account|/profile|/order|/invoice|/download|/doc" urls.txt > idor.txt

echo "[+] IDOR candidates:"
wc -l idor.txt

# ---------------------------------------
echo "[+] Searching for Secrets in JS"

cat js.txt | xargs -I % curl -s % | \
grep -Ei "apikey|token|secret|password|auth|key" > secrets.txt

echo "[+] Possible secrets:"
wc -l secrets.txt

# ---------------------------------------
echo "[+] Checking Subdomain Takeover"

subzy run --targets subs.txt > takeover.txt

echo "[+] Possible takeovers:"
wc -l takeover.txt

# ---------------------------------------
echo "[+] Checking for Cloud Buckets"

grep -E "s3.amazonaws.com|storage.googleapis.com|blob.core.windows.net" urls.txt > cloud-assets.txt

echo "[+] Cloud assets found:"
wc -l cloud-assets.txt

# ---------------------------------------
echo "[+] Searching GitHub for exposed secrets"

github-subdomains -d $domain > github.txt

echo "[+] GitHub findings:"
wc -l github.txt

# ---------------------------------------
echo "[+] Recon Completed"

echo ""
echo "Results saved in targets/$domain"
echo ""

echo "Key files:"
echo "subs.txt           -> discovered subdomains"
echo "live.txt           -> alive hosts"
echo "urls.txt           -> all URLs"
echo "api.txt            -> API endpoints"
echo "js-endpoints.txt   -> endpoints from JS"
echo "params.txt         -> parameters"
echo "fuzz.txt           -> fuzzable URLs"
echo "idor.txt           -> IDOR candidates"
echo "secrets.txt        -> possible secrets"
echo "takeover.txt       -> possible subdomain takeovers"
echo "cloud-assets.txt   -> cloud storage references"
echo "screenshots/       -> screenshots of live hosts"
