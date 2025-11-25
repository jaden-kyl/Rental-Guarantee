# Rental Guarantee Smart Contract

A decentralized rental agreement system built on the Stacks blockchain using Clarity, enabling landlords to accept tenants backed by credit delegation from guarantors.

## Overview

The RentalGuarantee smart contract facilitates secure rental agreements where guarantors provide credit backing for tenants. This system protects landlords while enabling tenants without sufficient funds to enter into rental agreements through trusted guarantors (family, friends, or organizations).

## Key Features

- **Credit Delegation**: Guarantors can delegate credit limits to tenants
- **Secure Deposits**: Deposits are held in the smart contract as collateral
- **Automated Tracking**: Credit usage and lease status are tracked on-chain
- **Transparent Process**: All parties can verify lease terms and credit availability
- **Flexible Management**: Support for lease termination and deposit claims

## How It Works

### 1. Credit Delegation (Guarantor)

A guarantor delegates a credit limit to a tenant, establishing the maximum amount they're willing to back:

```clarity
(contract-call? .rental-guarantee delegate-credit 'ST1TENANT... u10000000)
```

### 2. Lease Creation (Landlord)

A landlord creates a lease specifying the tenant, guarantor, rent amount, deposit, and duration:

```clarity
(contract-call? .rental-guarantee create-lease 
    'ST1TENANT...     ;; tenant address
    'ST1GUARANTOR...  ;; guarantor address
    u1000000          ;; monthly rent (in microSTX)
    u3000000          ;; deposit amount
    u52560)           ;; duration in blocks (~1 year)
```

When a lease is created:
- The deposit is transferred from the guarantor to the contract
- Credit usage is recorded
- The lease becomes active

### 3. Rent Payment (Tenant)

Tenants pay monthly rent directly to the landlord:

```clarity
(contract-call? .rental-guarantee pay-rent u1)
```

### 4. Lease Termination (Landlord)

**Option A: End lease and return deposit**
```clarity
(contract-call? .rental-guarantee end-lease u1)
```
- Deposit is returned to the guarantor
- Credit is released
- Lease is marked inactive

**Option B: Claim deposit for damages**
```clarity
(contract-call? .rental-guarantee claim-deposit u1)
```
- Deposit is transferred to the landlord
- Credit is released
- Lease is marked inactive

## Contract Functions

### Public Functions

#### `delegate-credit`
- **Caller**: Guarantor
- **Parameters**: `tenant` (principal), `credit-limit` (uint)
- **Description**: Delegates a credit limit to a tenant

#### `update-credit-limit`
- **Caller**: Guarantor
- **Parameters**: `tenant` (principal), `new-limit` (uint)
- **Description**: Updates the credit limit for a tenant (must be >= used credit)

#### `create-lease`
- **Caller**: Landlord
- **Parameters**: 
  - `tenant` (principal)
  - `guarantor` (principal)
  - `monthly-rent` (uint)
  - `deposit` (uint)
  - `duration-blocks` (uint)
- **Description**: Creates a new rental lease with guarantor backing

#### `pay-rent`
- **Caller**: Tenant
- **Parameters**: `lease-id` (uint)
- **Description**: Pays monthly rent to the landlord

#### `end-lease`
- **Caller**: Landlord
- **Parameters**: `lease-id` (uint)
- **Description**: Ends the lease and returns deposit to guarantor

#### `claim-deposit`
- **Caller**: Landlord
- **Parameters**: `lease-id` (uint)
- **Description**: Claims the deposit for damages

### Read-Only Functions

#### `get-lease`
- **Parameters**: `lease-id` (uint)
- **Returns**: Lease details or none
- **Description**: Retrieves lease information

#### `get-guarantor-credit`
- **Parameters**: `guarantor` (principal), `tenant` (principal)
- **Returns**: Credit information or none
- **Description**: Retrieves credit delegation details

#### `get-tenant-lease`
- **Parameters**: `tenant` (principal)
- **Returns**: Lease ID or none
- **Description**: Retrieves the active lease for a tenant

#### `get-available-credit`
- **Parameters**: `guarantor` (principal), `tenant` (principal)
- **Returns**: Available credit amount
- **Description**: Calculates remaining credit (limit - used)

## Data Structures

### Lease
```clarity
{
    landlord: principal,
    tenant: principal,
    guarantor: principal,
    monthly-rent: uint,
    deposit: uint,
    start-block: uint,
    end-block: uint,
    is-active: bool
}
```

### Guarantor Credit
```clarity
{
    credit-limit: uint,
    used-credit: uint
}
```

## Error Codes

- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Unauthorized access
- `u103` - Insufficient funds/credit
- `u104` - Resource already exists
- `u105` - Invalid amount
- `u106` - Lease is active

## Usage Example

### Complete Workflow

```clarity
;; Step 1: Guarantor delegates 10 STX credit to tenant
(contract-call? .rental-guarantee delegate-credit 
    'ST1TENANT... 
    u10000000)

;; Step 2: Landlord creates lease
;; Rent: 1 STX/month, Deposit: 3 STX, Duration: 1 year
(contract-call? .rental-guarantee create-lease 
    'ST1TENANT... 
    'ST1GUARANTOR... 
    u1000000 
    u3000000 
    u52560)

;; Step 3: Tenant pays rent each month
(contract-call? .rental-guarantee pay-rent u1)

;; Step 4: Landlord ends lease and returns deposit
(contract-call? .rental-guarantee end-lease u1)
```

## Security Features

- **Authorization Checks**: Only authorized parties can execute specific functions
- **Credit Validation**: Ensures sufficient credit before creating leases
- **Single Active Lease**: Prevents tenants from having multiple active leases
- **Deposit Protection**: Deposits are held securely in the contract
- **Block Height Validation**: Ensures rent payments within lease period

## Testing

Run tests using Clarinet:

```bash
clarinet test
```

## Deployment

1. Check contract syntax:
```bash
clarinet check
```

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

## Limitations

- Tenants can only have one active lease at a time
- Credit delegation must be established before lease creation
- Rent payments must be made manually by the tenant
- Deposit amount and monthly rent are fixed for the lease duration

## Future Enhancements

- Multi-lease support for tenants
- Automated rent payment schedules
- Partial deposit claims for minor damages
- Late payment penalties
- Rent adjustment mechanisms
- Dispute resolution system

## License

MIT License

## Contributing

Contributions are welcome! Please submit issues and pull requests for improvements.

## Support

For questions or issues, please open an issue on the project repository.