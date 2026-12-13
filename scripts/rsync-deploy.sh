#!/bin/bash
# ==============================================================================
# PoolCalc — deploy to the Axxess VPS (praxcil-vps, 156.155.250.193)
#
#   ./scripts/rsync-deploy.sh           release: bump, commit, tag, push, deploy
#   ./scripts/rsync-deploy.sh --check   pre-flight only, changes nothing
#
# The app moved off the Hostinger VPS in December 2026. This script does the
# release bookkeeping (version, commit, tag, push) and then hands the server
# side to the shared release tool in the PRAXCIL-VPS workspace, which:
#
#   builds the new release beside the live one  ->  checks the schema against
#   a throwaway database  ->  dumps the production database  ->  migrates
#   (drizzle-kit migrate)  ->  builds  ->  swaps the
#   /var/www/futronix-poolcalc symlink  ->  restarts PM2  ->  health-checks, and swaps
#   straight back if the check fails.
#
# A failed push ABORTS the deploy — divergent branches get fixed before
# anything reaches production.
# ==============================================================================

set -e
cd "$(dirname "$0")/.."

SSH_HOST="praxcil-vps"            # ~/.ssh/config alias, used by the release tool
SERVER_IP="156.155.250.193"
DOMAIN="poolcalc.futronix.co.za"
APP_NAME="PoolCalc"
APP_PORT=3006
PM2_NAME="poolcalc"
DB_NAME="poolcalc"
APP_KEY="futronix-poolcalc"      # directory under /var/www; differs from the domain
DEPLOY_TOOL="${PRAXCIL_VPS_TOOLS:-$HOME/Projects/PRAXCIL-VPS}/scripts/deploy-next-app.sh"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}================================================${NC}"
echo -e "${BLUE}  Deploying ${APP_NAME} to ${DOMAIN}${NC}"
echo -e "${BLUE}================================================${NC}\n"

# ----------------------------------------------------------- [1/4] Pre-flight
echo -e "${YELLOW}[1/4] Pre-flight...${NC}"
if [ ! -x "${DEPLOY_TOOL}" ]; then
    echo -e "${RED}Release tool not found: ${DEPLOY_TOOL}${NC}"
    echo -e "${RED}Set PRAXCIL_VPS_TOOLS to the PRAXCIL-VPS workspace.${NC}"
    exit 1
fi
if ! ssh -o BatchMode=yes -o ConnectTimeout=15 "${SSH_HOST}" true < /dev/null > /dev/null 2>&1; then
    echo -e "${RED}Cannot reach ${SSH_HOST}. Check ~/.ssh/config and the network.${NC}"
    exit 1
fi
# The domain must actually point at the server being deployed to — otherwise
# the release lands on a copy nobody is being served from.
RESOLVED=$(getent ahostsv4 "${DOMAIN}" | awk 'NR==1{print $1}')
if [ "${RESOLVED}" != "${SERVER_IP}" ]; then
    echo -e "${RED}${DOMAIN} resolves to '${RESOLVED:-nothing}', not ${SERVER_IP}.${NC}"
    echo -e "${RED}The live site is on a different server — not deploying.${NC}"
    exit 1
fi
echo -e "${GREEN}      Tool present, ${SSH_HOST} reachable, ${DOMAIN} -> ${SERVER_IP}${NC}\n"

if [ "$1" == "--check" ]; then
    echo -e "${GREEN}Pre-flight passed. Nothing was changed.${NC}"
    exit 0
fi

# ------------------------------------------------------------ [2/4] Version
# Format MAJOR.YYMM.PATCH — patch resets to 01 when the year-month rolls over.
echo -e "${YELLOW}[2/4] Bumping version...${NC}"
CURRENT_VERSION=$(node -p "require('./package.json').version")
IFS='.' read -r MAJOR YYMM PATCH <<< "$CURRENT_VERSION"
NOW_YYMM=$(date +"%y%m")

if [ "$YYMM" == "$NOW_YYMM" ]; then
    NEW_PATCH=$(printf "%02d" $((10#$PATCH + 1)))
else
    YYMM=$NOW_YYMM
    NEW_PATCH="01"
fi
NEW_VERSION="${MAJOR}.${YYMM}.${NEW_PATCH}"

sed -i "s/\"version\": \".*\"/\"version\": \"${NEW_VERSION}\"/" package.json
echo -e "${GREEN}      ${CURRENT_VERSION} -> ${NEW_VERSION}${NC}\n"

# --------------------------------------------------------- [3/4] Git commit
echo -e "${YELLOW}[3/4] Committing and pushing...${NC}"
git add .
git commit -m "$(cat <<EOF
Release v${NEW_VERSION}

Deploy to ${DOMAIN}
EOF
)" || echo "      (nothing to commit)"

git tag -a "v${NEW_VERSION}" -m "Release v${NEW_VERSION}" 2>/dev/null || true

if ! git push origin main --tags; then
    echo -e "${RED}      Push failed. Resolve divergent branches before deploying.${NC}"
    exit 1
fi
echo -e "${GREEN}      Pushed v${NEW_VERSION}${NC}\n"

# ------------------------------------------------------------ [4/4] Release
# Uploaded files and .env
# live in /var/www/.shared/futronix-poolcalc on the server and are linked into every
# release, so they survive a deploy.
echo -e "${YELLOW}[4/4] Building and switching the release on ${SSH_HOST}...${NC}"
APP_KEY="${APP_KEY}" "${DEPLOY_TOOL}" "${PM2_NAME}" "${DOMAIN}" "${APP_PORT}" "${DB_NAME}" "$(pwd)"

echo -e "\n${GREEN}================================================${NC}"
echo -e "${GREEN}  Deployed v${NEW_VERSION} to https://${DOMAIN}${NC}"
echo -e "${GREEN}================================================${NC}\n"

echo "Commands:"
echo "  Logs      ssh ${SSH_HOST} 'sudo -u appsvc -H pm2 logs ${PM2_NAME}'"
echo "  Status    ssh ${SSH_HOST} 'sudo -u appsvc -H pm2 status'"
echo "  Restart   ssh ${SSH_HOST} 'sudo -u appsvc -H pm2 restart ${PM2_NAME}'"
echo "  Releases  ssh ${SSH_HOST} 'ls -l /var/www/${APP_KEY} /var/www/.releases/${APP_KEY}'"
echo "  DB dumps  ssh ${SSH_HOST} 'ls -l /var/backups/predeploy'"
