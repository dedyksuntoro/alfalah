#!/usr/bin/env bash
# ==============================================================================
# Script Switch Environment (Developer vs Produksi)
# Masjid Al-Falah Smart Management & Digital Signage
# ==============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$SCRIPT_DIR/app"

# Pastikan direktori app ditemukan
if [ ! -d "$APP_DIR" ]; then
    APP_DIR="$SCRIPT_DIR"
fi

MODE="${1:-}"

case "$MODE" in
    prod|production|release)
        echo "🔄 Mengalihkan ke mode PRODUKSI (Release)..."
        cp "$APP_DIR/.env.production" "$APP_DIR/.env"
        echo "✅ Sukses! File app/.env sekarang aktif menggunakan Server Produksi:"
        echo "   👉 https://alfalahmlggdg.nipstudio.id/api"
        echo ""
        echo "Siap untuk build release:"
        echo "   cd app && flutter build apk --release"
        ;;
    dev|development|local)
        echo "🔄 Mengalihkan ke mode PENGEMBANGAN (Developer / Lokal)..."
        cp "$APP_DIR/.env.development" "$APP_DIR/.env"
        echo "✅ Sukses! File app/.env sekarang aktif menggunakan Server Lokal:"
        echo "   👉 http://192.168.210.11:8000/api (Android)"
        echo "   👉 http://localhost:8000/api (Desktop/Web)"
        ;;
    *)
        echo "Penggunaan: ./switch-env.sh [dev|prod]"
        echo ""
        echo "Pilihan mode:"
        echo "  ./switch-env.sh dev   -> Mode lokal / emulator (Development)"
        echo "  ./switch-env.sh prod  -> Mode server online (Production: alfalahmlggdg.nipstudio.id)"
        echo ""
        echo "Status saat ini di app/.env:"
        grep -E "^API_BASE_URL=" "$APP_DIR/.env" || true
        exit 1
        ;;
esac

