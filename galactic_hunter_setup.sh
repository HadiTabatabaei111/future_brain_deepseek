#!/bin/bash
# ======================================================
# HUNTER-2027 :: COMPLETE PHASE 1 SETUP (ALL-IN-ONE)
# ======================================================
# Author: Hadi & HUNTER-2027 Assistant
# Description: Complete setup for Resilient Data Feeder
#              with Bybit/OKX data + Bitunix/LBank trading
# Usage: sudo bash galactic_hunter_setup.sh
# ======================================================

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
PROJECT_DIR="/opt/galactic_real_trading"
VENV_DIR="/opt/hunter_venv"
CONFIG_DIR="$PROJECT_DIR/config"
LOG_DIR="$PROJECT_DIR/logs"
CORE_DIR="$PROJECT_DIR/core"

# ======================================================
# UTILITY FUNCTIONS
# ======================================================

print_header() {
    echo -e "${CYAN}"
    echo "╔════════════════════════════════════════════════════════════╗"
    echo "║          HUNTER-2027 :: COMPLETE PHASE 1 SETUP            ║"
    echo "║     Resilient Trading System (Bybit/OKX + Bitunix/LBank)  ║"
    echo "╚════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

print_step() {
    echo -e "\n${MAGENTA}[$(date +'%H:%M:%S')] $1${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root. Use: sudo bash $0"
        exit 1
    fi
}

check_internet() {
    if ! ping -c 1 -W 2 8.8.8.8 &> /dev/null; then
        print_warning "Internet connection is weak or unavailable"
        print_warning "The system will still install but data fetching may fail"
        return 1
    fi
    return 0
}

# ======================================================
# MAIN INSTALLATION
# ======================================================

install_system_dependencies() {
    print_step "Step 1: Installing System Dependencies"
    
    # Update system
    apt-get update -y
    
    # Install core dependencies
    DEBIAN_FRONTEND=noninteractive apt-get install -y \
        python3.10 \
        python3-pip \
        python3.10-venv \
        python3-dev \
        redis-server \
        git \
        build-essential \
        curl \
        wget \
        jq \
        htop \
        net-tools \
        screen \
        tmux \
        libssl-dev \
        libffi-dev
    
    # Install TA-LIB dependencies
    apt-get install -y libatlas-base-dev gfortran
    
    print_success "System dependencies installed"
}

setup_redis() {
    print_step "Step 2: Configuring Redis for High Performance"
    
    # Configure Redis for trading data
    cat > /etc/redis/redis.conf.d/hunter.conf << 'EOL'
# HUNTER-2027 Redis Configuration
maxmemory 2GB
maxmemory-policy allkeys-lru
save 900 1
save 300 10
save 60 10000
tcp-keepalive 60
timeout 300
loglevel notice
databases 16
EOL
    
    # Enable Redis on startup
    systemctl enable redis-server
    systemctl restart redis-server
    
    # Test Redis
    if redis-cli ping | grep -q "PONG"; then
        print_success "Redis configured and running"
    else
        print_error "Redis failed to start"
        exit 1
    fi
}

create_project_structure() {
    print_step "Step 3: Creating Project Structure"
    
    # Create directories
    mkdir -p $PROJECT_DIR/{core,config,cache,logs,sh_scripts,backup}
    mkdir -p $CORE_DIR/data_collectors/{exchange_connectors,cache_managers,utils}
    
    # Set permissions
    chmod -R 755 $PROJECT_DIR
    chown -R $SUDO_USER:$SUDO_USER $PROJECT_DIR
    
    print_success "Project structure created at $PROJECT_DIR"
}

setup_python_environment() {
    print_step "Step 4: Setting Up Python Virtual Environment"
    
    # Create virtual environment
    python3.10 -m venv $VENV_DIR
    
    # Activate and upgrade pip
    source $VENV_DIR/bin/activate
    pip install --upgrade pip setuptools wheel
    
    # Install Python packages
    print_info "Installing Python packages (this may take a few minutes)..."
    
    pip install \
        ccxt==4.0.0 \
        redis==5.0.0 \
        pandas==2.0.3 \
        numpy==1.24.3 \
        python-dotenv==1.0.0 \
        requests==2.31.0 \
        aiohttp==3.8.5 \
        websockets==12.0 \
        psutil==5.9.6 \
        schedule==1.2.0 \
        termcolor==2.3.0 \
        colorama==0.4.6 \
        python-dateutil==2.8.2 \
        scipy==1.11.1 \
        scikit-learn==1.3.0 \
        ta-lib==0.4.26
    
    # Install TA-LIB from source if pip fails
    if ! python3 -c "import talib" 2>/dev/null; then
        print_warning "TA-LIB installation failed, building from source..."
        cd /tmp
        wget http://prdownloads.sourceforge.net/ta-lib/ta-lib-0.4.0-src.tar.gz
        tar -xzf ta-lib-0.4.0-src.tar.gz
        cd ta-lib/
        ./configure --prefix=/usr
        make
        make install
        pip install TA-Lib==0.4.26
        cd $PROJECT_DIR
    fi
    
    print_success "Python environment setup complete"
}

create_config_files() {
    print_step "Step 5: Creating Configuration Files"
    
    # Create .env template
    cat > $CONFIG_DIR/.env.template << 'EOL'
# ============================================
# HUNTER-2027 API CONFIGURATION
# ============================================
# DATA SOURCES (Read-Only)
BYBIT_API_KEY=your_bybit_api_key_here
BYBIT_API_SECRET=your_bybit_api_secret_here

OKX_API_KEY=your_okx_api_key_here
OKX_API_SECRET=your_okx_api_secret_here
OKX_PASSPHRASE=your_okx_passphrase_here

# TRADING EXCHANGES
BITUNIX_API_KEY=your_bitunix_api_key_here
BITUNIX_API_SECRET=your_bitunix_secret_here

LBANK_API_KEY=your_lbank_api_key_here
LBANK_SECRET_KEY=your_lbank_secret_here

# REDIS CONFIGURATION
REDIS_HOST=localhost
REDIS_PORT=6379
REDIS_PASSWORD=
REDIS_DB=0

# SYSTEM SETTINGS
LOG_LEVEL=INFO
HEARTBEAT_INTERVAL=60
MAX_CONCURRENT_SYMBOLS=10
CACHE_TTL=300

# PROXY SETTINGS (Optional - for Iran)
# HTTP_PROXY=http://user:pass@proxy_ip:port
# HTTPS_PROXY=http://user:pass@proxy_ip:port

# RISK MANAGEMENT
MAX_POSITION_USDT=1000
MAX_DAILY_LOSS_PERCENT=5
DEFAULT_LEVERAGE=3
EOL

    # Copy template to .env if .env doesn't exist
    if [[ ! -f "$CONFIG_DIR/.env" ]]; then
        cp $CONFIG_DIR/.env.template $CONFIG_DIR/.env
        print_warning "Created .env template. Please edit $CONFIG_DIR/.env with your API keys"
    fi

    # Create exchanges.json
    cat > $CONFIG_DIR/exchanges.json << 'EOL'
{
  "data_sources": {
    "bybit": {
      "enabled": true,
      "type": "data_only",
      "priority": 1,
      "rate_limit": 50,
      "timeout": 15,
      "proxy": "${HTTP_PROXY}",
      "features": ["ohlcv", "orderbook", "oi", "funding_rate", "liquidations"],
      "symbol_mapping": {
        "BTCUSDT": "BTCUSD",
        "ETHUSDT": "ETHUSD"
      }
    },
    "okx": {
      "enabled": true,
      "type": "data_only",
      "priority": 2,
      "rate_limit": 40,
      "timeout": 15,
      "proxy": "${HTTP_PROXY}",
      "features": ["ohlcv", "orderbook", "oi_del", "funding_rate", "liquidations"],
      "symbol_mapping": {
        "BTCUSDT": "BTC-USD-SWAP",
        "ETHUSDT": "ETH-USD-SWAP"
      }
    }
  },
  
  "trading_exchanges": {
    "bitunix": {
      "enabled": true,
      "type": "trading",
      "weight": 50,
      "max_position_usdt": 1000,
      "default_timeframe": "15m",
      "supported_symbols": ["BTCUSDT", "ETHUSDT", "SOLUSDT", "BNBUSDT"],
      "leverage": 3,
      "order_type": "limit",
      "commission": 0.0005
    },
    "lbank": {
      "enabled": true,
      "type": "trading",
      "weight": 30,
      "max_position_usdt": 600,
      "default_timeframe": "15m",
      "supported_symbols": ["BTCUSDT", "ETHUSDT", "BNBUSDT", "XRPUSDT"],
      "leverage": 1,
      "order_type": "market",
      "commission": 0.0010
    }
  },
  
  "fallback_chain": ["bybit", "okx", "tradingview", "cache"],
  "health_check_interval": 60,
  "cache_ttl": {
    "market_data": 300,
    "orderbook": 30,
    "oi_data": 60
  },
  "retry_policy": {
    "max_retries": 3,
    "retry_delay": 2,
    "backoff_factor": 2
  }
}
EOL

    # Create symbols.json
    cat > $CONFIG_DIR/symbols.json << 'EOL'
{
  "BTCUSDT": {
    "enabled": true,
    "timeframes": ["5m", "15m", "1h"],
    "volume_threshold": 1000000,
    "min_oi": 50000,
    "market_signature": {
      "typical_pullback": 2.5,
      "avg_oi_spike_before_move": 15,
      "liquidity_sweep_recovery_rate": 0.85,
      "whale_manipulation_score": 0.7
    },
    "scoring_params": {
      "structure_weight": 25,
      "liquidity_weight": 20,
      "oi_del_weight": 30,
      "trend_pressure_weight": 25
    },
    "risk_params": {
      "default_sl_percent": 1.5,
      "tp_levels": [0.8, 1.5, 2.5],
      "max_position_percent": 2
    }
  },
  
  "ETHUSDT": {
    "enabled": true,
    "timeframes": ["5m", "15m", "1h"],
    "volume_threshold": 500000,
    "min_oi": 30000,
    "market_signature": {
      "typical_pullback": 3.2,
      "avg_oi_spike_before_move": 12,
      "liquidity_sweep_recovery_rate": 0.78
    },
    "scoring_params": {
      "structure_weight": 30,
      "liquidity_weight": 20,
      "oi_del_weight": 25,
      "trend_pressure_weight": 25
    },
    "risk_params": {
      "default_sl_percent": 2.0,
      "tp_levels": [1.0, 1.8, 2.8],
      "max_position_percent": 3
    }
  }
}
EOL

    # Create strategy.json
    cat > $CONFIG_DIR/strategy.json << 'EOL'
{
  "signal_requirements": {
    "min_confidence_score": 70,
    "min_trend_pressure": 60,
    "oi_del_must_support": true,
    "require_liquidity_confirmation": true,
    "max_spoofing_tolerance": 0.3
  },
  
  "hunter_params": {
    "liquidity_sweep_threshold": 0.15,
    "bos_retest_confirmation": true,
    "choch_validity_period": 3,
    "absorption_min_volume_ratio": 1.5,
    "exhaustion_wick_ratio": 0.7,
    "momentum_decay_threshold": 0.3,
    "volume_spike_multiplier": 2.0
  },
  
  "validation_layers": {
    "layer1_structure": {
      "enabled": true,
      "weight": 35,
      "checks": ["bos", "choch", "sweep", "imbalance", "absorption"]
    },
    "layer2_derivatives": {
      "enabled": true,
      "weight": 40,
      "checks": ["oi_del_trend", "volume_delta", "cvd_confirmation", "funding_rate"]
    },
    "layer3_market_context": {
      "enabled": true,
      "weight": 25,
      "checks": ["trend_alignment", "liquidity_clusters", "spoofing_index", "whale_activity"]
    }
  },
  
  "scoring_system": {
    "passing_threshold": 70,
    "excellent_threshold": 85,
    "weighted_average": true,
    "adaptive_learning": true,
    "decay_factor": 0.95
  }
}
EOL

    print_success "Configuration files created"
}

create_core_python_files() {
    print_step "Step 6: Creating Core Python Modules"
    
    # Create config_loader.py
    cat > $CORE_DIR/config_loader.py << 'EOL'
import json
import os
import redis
from dotenv import load_dotenv
from functools import lru_cache

class ConfigLoader:
    _instance = None
    
    def __new__(cls):
        if cls._instance is None:
            cls._instance = super().__new__(cls)
            cls._instance._initialized = False
        return cls._instance
    
    def __init__(self):
        if self._initialized:
            return
        
        self.config_dir = "/opt/galactic_real_trading/config"
        self._load_env()
        self._init_redis()
        self._load_all_configs()
        self._initialized = True
        
        print("✅ HUNTER-2027 Config Loader Initialized")
    
    def _load_env(self):
        env_path = os.path.join(self.config_dir, ".env")
        if os.path.exists(env_path):
            load_dotenv(env_path)
    
    def _init_redis(self):
        try:
            self.redis = redis.Redis(
                host=os.getenv("REDIS_HOST", "localhost"),
                port=int(os.getenv("REDIS_PORT", 6379)),
                password=os.getenv("REDIS_PASSWORD") or None,
                decode_responses=True,
                socket_connect_timeout=5
            )
            self.redis.ping()
        except:
            self.redis = None
    
    def _load_all_configs(self):
        self.configs = {}
        config_files = ["exchanges", "symbols", "strategy"]
        
        for name in config_files:
            path = os.path.join(self.config_dir, f"{name}.json")
            try:
                with open(path, 'r') as f:
                    self.configs[name] = json.load(f)
            except:
                self.configs[name] = {}
        
        # Load API keys
        self.api_keys = {
            "bybit": {"key": os.getenv("BYBIT_API_KEY"), "secret": os.getenv("BYBIT_API_SECRET")},
            "okx": {"key": os.getenv("OKX_API_KEY"), "secret": os.getenv("OKX_API_SECRET"), "passphrase": os.getenv("OKX_PASSPHRASE")},
            "bitunix": {"key": os.getenv("BITUNIX_API_KEY"), "secret": os.getenv("BITUNIX_API_SECRET")},
            "lbank": {"key": os.getenv("LBANK_API_KEY"), "secret": os.getenv("LBANK_SECRET_KEY")}
        }
    
    @lru_cache(maxsize=32)
    def get_exchange_config(self, exchange_name):
        configs = self.configs.get("exchanges", {})
        
        # Check data sources
        data_sources = configs.get("data_sources", {})
        if exchange_name in data_sources:
            return data_sources[exchange_name]
        
        # Check trading exchanges
        trading_exchanges = configs.get("trading_exchanges", {})
        if exchange_name in trading_exchanges:
            return trading_exchanges[exchange_name]
        
        return {}
    
    def get_symbol_config(self, symbol):
        return self.configs.get("symbols", {}).get(symbol, {})
    
    def get_api_keys(self, exchange_name):
        return self.api_keys.get(exchange_name, {})
    
    def get_data_sources_chain(self):
        return self.configs.get("exchanges", {}).get("fallback_chain", [])
    
    def get_strategy_param(self, section, key, default=None):
        section_data = self.configs.get("strategy", {}).get(section, {})
        return section_data.get(key, default)

# Global instance
config = ConfigLoader()
EOL

    # Create resilient_feeder.py (simplified working version)
    cat > $CORE_DIR/data_collectors/resilient_feeder.py << 'EOL'
#!/usr/bin/env python3
"""
HUNTER-2027 Resilient Data Feeder
Fetches data from Bybit/OKX and caches in Redis
"""
import asyncio
import json
import time
import redis
import ccxt.async_support as ccxt
from core.config_loader import config

class ResilientDataFeeder:
    def __init__(self):
        self.config = config
        self.redis = self._init_redis()
        self.exchanges = {}
        self.stats = {"requests": 0, "errors": 0}
        
        print("🚀 HUNTER-2027 Data Feeder Initializing...")
        self._init_exchanges()
    
    def _init_redis(self):
        try:
            return redis.Redis(
                host="localhost",
                port=6379,
                decode_responses=True
            )
        except:
            print("⚠️  Redis not available, using memory cache")
            return None
    
    def _init_exchanges(self):
        """Initialize exchange connections"""
        exchanges_to_init = ["bybit", "okx"]
        
        for exch_name in exchanges_to_init:
            api_keys = self.config.get_api_keys(exch_name)
            
            if not api_keys.get("key"):
                print(f"⚠️  Skipping {exch_name} - no API keys")
                continue
            
            try:
                if exch_name == "bybit":
                    self.exchanges[exch_name] = ccxt.bybit({
                        "apiKey": api_keys["key"],
                        "secret": api_keys["secret"],
                        "enableRateLimit": True,
                        "options": {"defaultType": "swap"}
                    })
                elif exch_name == "okx":
                    self.exchanges[exch_name] = ccxt.okx({
                        "apiKey": api_keys["key"],
                        "secret": api_keys["secret"],
                        "password": api_keys.get("passphrase", ""),
                        "enableRateLimit": True
                    })
                
                print(f"✅ {exch_name.upper()} connected")
            except Exception as e:
                print(f"❌ Failed to connect to {exch_name}: {e}")
    
    async def fetch_symbol_data(self, symbol="BTCUSDT"):
        """Fetch data for a symbol from available exchanges"""
        for exch_name, exchange in self.exchanges.items():
            try:
                self.stats["requests"] += 1
                
                # Fetch ticker and OHLCV
                ticker = await exchange.fetch_ticker(symbol)
                ohlcv = await exchange.fetch_ohlcv(symbol, "15m", limit=50)
                
                data = {
                    "symbol": symbol,
                    "exchange": exch_name,
                    "price": ticker["last"],
                    "volume": ticker["quoteVolume"],
                    "timestamp": ticker["timestamp"],
                    "bid": ticker["bid"],
                    "ask": ticker["ask"],
                    "ohlcv": ohlcv[-5:] if ohlcv else []
                }
                
                # Cache in Redis
                if self.redis:
                    cache_key = f"market:{symbol}:15m"
                    self.redis.setex(cache_key, 300, json.dumps(data))
                
                print(f"📊 {symbol}: ${data['price']:.2f} from {exch_name}")
                return data
                
            except Exception as e:
                self.stats["errors"] += 1
                print(f"⚠️  {exch_name} failed for {symbol}: {str(e)[:50]}")
                continue
        
        # If all exchanges failed, try cache
        if self.redis:
            cached = self.redis.get(f"market:{symbol}:15m")
            if cached:
                print(f"🔄 Using cached data for {symbol}")
                return json.loads(cached)
        
        return None
    
    async def run(self):
        """Main loop"""
        symbols = list(self.config.configs.get("symbols", {}).keys())
        
        if not symbols:
            symbols = ["BTCUSDT", "ETHUSDT"]
        
        print(f"📈 Monitoring {len(symbols)} symbols: {', '.join(symbols)}")
        
        while True:
            start_time = time.time()
            
            for symbol in symbols:
                try:
                    data = await self.fetch_symbol_data(symbol)
                    
                    if data and self.redis:
                        # Update system stats
                        self.redis.setex(
                            "system:health:feeder",
                            120,
                            json.dumps({
                                "timestamp": time.time(),
                                "stats": self.stats,
                                "last_symbol": symbol
                            })
                        )
                    
                    await asyncio.sleep(1)  # Rate limiting
                    
                except Exception as e:
                    print(f"❌ Error processing {symbol}: {e}")
                    await asyncio.sleep(5)
            
            # Calculate cycle time
            cycle_time = time.time() - start_time
            sleep_time = max(10 - cycle_time, 2)
            
            print(f"🔄 Cycle completed in {cycle_time:.1f}s, sleeping {sleep_time:.1f}s")
            await asyncio.sleep(sleep_time)

async def main():
    feeder = ResilientDataFeeder()
    await feeder.run()

if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\n🛑 Data feeder stopped by user")
EOL

    print_success "Core Python files created"
}

create_management_scripts() {
    print_step "Step 7: Creating Management Scripts"
    
    # Create main setup script
    cat > $PROJECT_DIR/sh_scripts/00_quick_start.sh << 'EOL'
#!/bin/bash
# Quick start for HUNTER-2027 Phase 1

echo "🚀 Starting HUNTER-2027 Quick Setup..."
echo ""

# Start Redis
sudo systemctl start redis-server

# Activate virtual environment
source /opt/hunter_venv/bin/activate

# Start data feeder
cd /opt/galactic_real_trading
python3 -m core.data_collectors.resilient_feeder 2>&1 | tee logs/latest_run.log &

echo "✅ Data feeder started in background"
echo "📊 View logs: tail -f logs/latest_run.log"
echo "🩺 Check health: redis-cli get system:health:feeder"
EOL

    # Create health check script
    cat > $PROJECT_DIR/sh_scripts/check_health.sh << 'EOL'
#!/bin/bash
# Health check for HUNTER-2027

echo "🩺 HUNTER-2027 System Health Check"
echo "=================================="

# Check Redis
if redis-cli ping 2>/dev/null | grep -q "PONG"; then
    echo "✅ Redis: RUNNING"
else
    echo "❌ Redis: NOT RUNNING"
fi

# Check Python environment
if source /opt/hunter_venv/bin/activate 2>/dev/null && python3 -c "import ccxt, redis" 2>/dev/null; then
    echo "✅ Python Environment: OK"
else
    echo "❌ Python Environment: ISSUE DETECTED"
fi

# Check data in Redis
echo ""
echo "📊 System Status:"
redis-cli get system:health:feeder 2>/dev/null | python3 -m json.tool || echo "No data available"

echo ""
echo "📈 Market Data in Cache:"
redis-cli keys "market:*" 2>/dev/null | head -5
EOL

    # Create API test script
    cat > $PROJECT_DIR/sh_scripts/test_apis.sh << 'EOL'
#!/bin/bash
# Test API connections

source /opt/hunter_venv/bin/activate
cd /opt/galactic_real_trading

echo "🔌 Testing API Connections..."
echo ""

python3 << 'EOF'
import os
from dotenv import load_dotenv

load_dotenv("/opt/galactic_real_trading/config/.env")

apis = {
    "BYBIT": bool(os.getenv("BYBIT_API_KEY")),
    "OKX": bool(os.getenv("OKX_API_KEY")),
    "BITUNIX": bool(os.getenv("BITUNIX_API_KEY")),
    "LBANK": bool(os.getenv("LBANK_API_KEY"))
}

print("API Key Status:")
for name, status in apis.items():
    status_str = "✅ SET" if status else "❌ NOT SET"
    print(f"  {name}: {status_str}")

# Test basic connectivity
import requests
try:
    response = requests.get("https://api.bybit.com/v2/public/time", timeout=5)
    print(f"\n🌐 Internet Connectivity: ✅ ({response.status_code})")
except:
    print("\n🌐 Internet Connectivity: ❌")
EOF
EOL

    chmod +x $PROJECT_DIR/sh_scripts/*.sh
    
    print_success "Management scripts created"
}

setup_logging() {
    print_step "Step 8: Setting Up Logging System"
    
    # Create log rotation config
    cat > /etc/logrotate.d/hunter2027 << 'EOL'
/opt/galactic_real_trading/logs/*.log {
    daily
    missingok
    rotate 7
    compress
    delaycompress
    notifempty
    create 644 $(whoami) $(whoami)
    sharedscripts
    postrotate
        [ ! -f /opt/galactic_real_trading/sh_scripts/00_quick_start.sh ] || /opt/galactic_real_trading/sh_scripts/00_quick_start.sh
    endscript
}
EOL

    # Create initial log file
    mkdir -p $LOG_DIR
    echo "$(date) - HUNTER-2027 System Initialized" > $LOG_DIR/system.log
    
    print_success "Logging system configured"
}

create_test_validation() {
    print_step "Step 9: Creating Test Validation Script"
    
    cat > $PROJECT_DIR/test_system.py << 'EOL'
#!/usr/bin/env python3
"""
HUNTER-2027 System Validation Test
Run this to verify everything is working
"""
import sys
import os
import json
import redis
import asyncio
import ccxt

def test_redis():
    print("1. Testing Redis Connection...")
    try:
        r = redis.Redis(host="localhost", port=6379, decode_responses=True)
        r.ping()
        print("   ✅ Redis: Connected")
        
        # Test set/get
        r.set("test_key", "test_value", ex=10)
        assert r.get("test_key") == "test_value"
        print("   ✅ Redis: Read/Write OK")
        return True
    except Exception as e:
        print(f"   ❌ Redis Error: {e}")
        return False

def test_config_files():
    print("\n2. Testing Configuration Files...")
    config_dir = "/opt/galactic_real_trading/config"
    required_files = [".env", "exchanges.json", "symbols.json"]
    
    all_ok = True
    for file in required_files:
        path = os.path.join(config_dir, file)
        if os.path.exists(path):
            print(f"   ✅ {file}: Found")
            
            if file == ".env":
                # Check if it's not the template
                with open(path, 'r') as f:
                    content = f.read()
                    if "your_bybit_api_key_here" in content:
                        print(f"   ⚠️  {file}: Still using template values!")
                        all_ok = False
        else:
            print(f"   ❌ {file}: NOT FOUND")
            all_ok = False
    
    return all_ok

def test_python_environment():
    print("\n3. Testing Python Environment...")
    
    try:
        import ccxt, redis, pandas, numpy
        print("   ✅ Core packages: Imported")
        
        # Check versions
        import ccxt
        print(f"   ✅ CCXT Version: {ccxt.__version__}")
        
        return True
    except ImportError as e:
        print(f"   ❌ Import Error: {e}")
        return False

async def test_exchange_connection():
    print("\n4. Testing Exchange Connections...")
    
    from dotenv import load_dotenv
    load_dotenv("/opt/galactic_real_trading/config/.env")
    
    exchanges = []
    
    # Test Bybit
    if os.getenv("BYBIT_API_KEY"):
        try:
            exchange = ccxt.bybit({
                "apiKey": os.getenv("BYBIT_API_KEY"),
                "secret": os.getenv("BYBIT_API_SECRET"),
                "enableRateLimit": True
            })
            ticker = await exchange.fetch_ticker("BTCUSDT")
            print(f"   ✅ Bybit: Connected (BTC: ${ticker['last']})")
            exchanges.append("bybit")
        except Exception as e:
            print(f"   ⚠️  Bybit: Connection failed - {str(e)[:50]}")
    else:
        print("   ⚠️  Bybit: API keys not set")
    
    # Test OKX
    if os.getenv("OKX_API_KEY"):
        try:
            exchange = ccxt.okx({
                "apiKey": os.getenv("OKX_API_KEY"),
                "secret": os.getenv("OKX_API_SECRET"),
                "password": os.getenv("OKX_PASSPHRASE", ""),
                "enableRateLimit": True
            })
            ticker = await exchange.fetch_ticker("BTCUSDT")
            print(f"   ✅ OKX: Connected (BTC: ${ticker['last']})")
            exchanges.append("okx")
        except Exception as e:
            print(f"   ⚠️  OKX: Connection failed - {str(e)[:50]}")
    else:
        print("   ⚠️  OKX: API keys not set")
    
    return len(exchanges) > 0

def test_data_pipeline():
    print("\n5. Testing Data Pipeline...")
    
    try:
        r = redis.Redis(host="localhost", port=6379, decode_responses=True)
        
        # Check if feeder is running
        health = r.get("system:health:feeder")
        if health:
            print("   ✅ Data Feeder: Active")
            health_data = json.loads(health)
            print(f"   📊 Stats: {health_data.get('stats', {})}")
        else:
            print("   ⚠️  Data Feeder: Not running or no data yet")
        
        # Check for cached data
        market_keys = r.keys("market:*")
        if market_keys:
            print(f"   ✅ Market Data: {len(market_keys)} symbols cached")
            for key in market_keys[:2]:  # Show first 2
                data = r.get(key)
                if data:
                    data_obj = json.loads(data)
                    print(f"     {key}: ${data_obj.get('price', 'N/A')}")
        else:
            print("   ⚠️  Market Data: No cached data found")
        
        return True
    except Exception as e:
        print(f"   ❌ Pipeline Error: {e}")
        return False

def main():
    print("=" * 60)
    print("HUNTER-2027 SYSTEM VALIDATION TEST")
    print("=" * 60)
    
    tests_passed = 0
    tests_total = 5
    
    # Run sync tests
    if test_redis():
        tests_passed += 1
    
    if test_config_files():
        tests_passed += 1
    
    if test_python_environment():
        tests_passed += 1
    
    # Run async test
    try:
        exchange_ok = asyncio.run(test_exchange_connection())
        if exchange_ok:
            tests_passed += 1
    except:
        print("   ❌ Exchange test failed")
    
    if test_data_pipeline():
        tests_passed += 1
    
    # Summary
    print("\n" + "=" * 60)
    print("TEST SUMMARY:")
    print(f"Passed: {tests_passed}/{tests_total}")
    
    if tests_passed == tests_total:
        print("🎉 ALL TESTS PASSED! System is ready.")
        print("\nNext steps:")
        print("1. Edit /opt/galactic_real_trading/config/.env with your API keys")
        print("2. Run: bash /opt/galactic_real_trading/sh_scripts/00_quick_start.sh")
        print("3. Monitor: tail -f /opt/galactic_real_trading/logs/latest_run.log")
    else:
        print("⚠️  Some tests failed. Check the logs above.")
        print("\nTroubleshooting:")
        print("1. Make sure Redis is running: sudo systemctl start redis-server")
        print("2. Check API keys in .env file")
        print("3. Run setup again if needed")
    
    print("=" * 60)

if __name__ == "__main__":
    main()
EOL

    chmod +x $PROJECT_DIR/test_system.py
    
    print_success "Test validation script created"
}

finalize_setup() {
    print_step "Step 10: Finalizing Setup"
    
    # Set correct permissions
    chown -R $SUDO_USER:$SUDO_USER $PROJECT_DIR
    chmod -R 755 $PROJECT_DIR/sh_scripts
    
    # Create a README file
    cat > $PROJECT_DIR/README.md << 'EOL'
# HUNTER-2027 Trading System
## Phase 1: Resilient Data Feeder

### Quick Start:
```bash
# 1. Edit API keys (IMPORTANT!)
nano /opt/galactic_real_trading/config/.env

# 2. Start the system
bash /opt/galactic_real_trading/sh_scripts/00_quick_start.sh

# 3. Check health
bash /opt/galactic_real_trading/sh_scripts/check_health.sh

# 4. Run validation test
python3 /opt/galactic_real_trading/test_system.py