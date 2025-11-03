## Overview

This PR introduces the payroll-oracle smart contract, a comprehensive oracle system for Layer2 Payroll platform. The contract manages exchange rate feeds, payroll period tracking, and employee payment records with multi-source data aggregation and verification mechanisms.

## Changes

### Smart Contract: payroll-oracle

A complete payroll oracle system built in Clarity:

**Core Features:**
- Exchange rate feed management
- Multi-source rate aggregation with confidence scoring
- Payroll period creation and tracking
- Employee payment recording and verification
- Source authorization and reputation management
- Data freshness validation

**Exchange Rate Management:**
- Submit exchange rates from authorized sources
- Track rate submissions per source and timestamp
- Verify rates based on minimum source requirements
- Aggregate rates with median calculation
- Monitor rate freshness (1-day default)

**Payroll Processing:**
- Create payroll periods with duration and employee count
- Record individual employee payments with exchange rates
- Track payment status and execution block
- Finalize payroll periods after completion
- Maintain complete payment history

**Read-Only Functions:**
- `get-exchange-rate`: Retrieve current exchange rate for currency pair
- `get-source-info`: Check source authorization and reputation
- `get-rate-submission`: View specific rate submission details
- `get-aggregated-rate`: Fetch aggregated rates at specific block height
- `get-payroll-period`: Query payroll period information
- `get-employee-payment`: Access employee payment records
- `is-source-authorized`: Verify source authorization status
- `is-rate-verified`: Check if rate is verified and fresh

**Public Functions:**
- `add-authorized-source`: Register new data sources
- `deactivate-source`: Disable underperforming sources
- `submit-exchange-rate`: Submit rate data from authorized sources
- `verify-exchange-rate`: Verify rates after validation
- `aggregate-rates`: Combine multiple sources into consensus rate
- `create-payroll-period`: Initialize new payroll period
- `record-payment`: Log employee payment with exchange rate
- `finalize-payroll-period`: Mark period as processed
- `update-min-sources`: Configure minimum source requirements
- `update-max-rate-age`: Set rate freshness threshold
- `update-source-reputation`: Adjust source reliability scores

## Technical Details

**Line Count:** 373 lines of Clarity code

**Security Features:**
- Multi-source validation (3 sources minimum)
- Source authorization and reputation tracking
- Rate freshness checks (1-day maximum age)
- Owner-only administrative functions
- Active source verification for submissions
- Confidence scoring based on source count

**Oracle Design:**
- Decentralized data aggregation
- Source reputation system for reliability
- Stale rate detection and prevention
- Submission history tracking per source
- Flexible configuration for different currencies

**Payroll Features:**
- Period-based payroll organization
- Employee-level payment tracking
- Exchange rate recording for audit trails
- Payment status verification
- Block-level timestamp accuracy

## Testing

Contract passes `clarinet check` with warnings only for unchecked inputs (expected for user-provided data).

## Impact

This contract enables:
- Reliable exchange rate data for payroll calculations
- Transparent payment tracking on Layer2
- Automated payroll processing with oracle integration
- Source accountability through reputation system
- Complete audit trail for compliance
- Scalable multi-currency payroll support
