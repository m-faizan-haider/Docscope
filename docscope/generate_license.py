#!/usr/bin/env python3
"""
DocScope Enterprise — Cryptographic License Key Generator
===========================================================
Usage:
    python generate_license.py --company "Apex Medical Labs" --tier enterprise --days 365 --docs 2000 --users 100
"""

import sys
import os
import argparse

# Ensure backend directory is in path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "backend"))
from services.license_service import generate_license_key, verify_license_key

def main():
    parser = argparse.ArgumentParser(description="Generate DocScope Sovereign Enterprise License Keys")
    parser.add_argument("--company", "-c", required=True, help="Registered Company / Organization Name")
    parser.add_argument("--tier", "-t", default="enterprise", choices=["starter", "pro", "enterprise"], help="Subscription tier")
    parser.add_argument("--days", "-d", type=int, default=365, help="Validity period in days (default: 365)")
    parser.add_argument("--docs", type=int, default=1000, help="Maximum document index limit")
    parser.add_argument("--users", type=int, default=50, help="Maximum authorized user accounts")

    args = parser.parse_args()

    key = generate_license_key(
        company_name=args.company,
        plan_tier=args.tier,
        days_valid=args.days,
        max_docs=args.docs,
        max_users=args.users,
    )

    verification = verify_license_key(key, expected_company=args.company)

    print("\n" + "=" * 70)
    print("      DOCSCOPE ENTERPRISE — OFFICIAL AIR-GAPPED LICENSE KEY")
    print("=" * 70)
    print(f"  Company Name : {args.company}")
    print(f"  Tier Level   : {args.tier.upper()}")
    print(f"  Valid Days   : {args.days} Days (Expires: {verification['payload']['expires_at']})")
    print(f"  Max Limits   : {args.docs} Documents • {args.users} Users")
    print(f"  Air-Gapped   : 100% Cryptographically Verified (No Internet)")
    print("-" * 70)
    print(f"\n  LICENSE KEY:\n  {key}\n")
    print("=" * 70)
    print("  Deliver this license string to the client's Company Administrator.")
    print("  They paste it into DocScope Settings -> License to activate.\n")

if __name__ == "__main__":
    main()
