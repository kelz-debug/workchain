# WorkChain - Work History Validator

**Where Experience Meets Verification**

## Overview

WorkChain is a decentralized employment verification system built on Stacks blockchain. It enables employers to validate work history through a peer-to-peer credentialing network, ensuring authentic professional credentials.

## Features

- **Work History Submission**: Employers can submit employment records for verification
- **Peer Verification**: Career verifiers stake credits to validate employment history
- **Credibility Rewards**: Successful verifications earn credibility-based rewards
- **Credit System**: Transparent credit tracking for all professional interactions

## Contract Functions

### Public Functions

- `submit-work-history(verification-fee, credibility-boost, employment-duration)`: Submit employment record for verification
- `verify-employment(position-id)`: Verify a submitted employment record
- `finalize-verification(position-id)`: Complete verification and distribute rewards

### Read-Only Functions

- `get-position-record(position-id)`: Retrieve employment record details
- `get-credit-balance(professional)`: Check user's credit balance
- `get-workchain-analytics()`: View platform statistics

## Position Status Flow

1. `AWAITING_VERIFIER` - Employment record pending verification
2. `UNDER_REVIEW` - Record is being verified by a career verifier
3. `VERIFIED` - Employment record has been successfully verified

## Getting Started

1. Deploy the contract to your Stacks environment
2. Employers call `submit-work-history` to submit employment records
3. Verifiers use `verify-employment` to stake credits and begin verification
4. After review period, use `finalize-verification` to complete the process

## Use Cases

- **HR Departments**: Verify candidate employment history
- **Recruitment Agencies**: Build trusted professional networks
- **Freelancers**: Establish verified work credentials
- **Background Checks**: Decentralized employment verification

## Error Codes

- `u100`: Not employer
- `u101`: Position already verified
- `u102`: Insufficient credits
- `u103`: Position inactive
- `u104`: Verification not complete

## Security Features

- Employer-only finalization rights
- Credit balance verification before staking
- Time-locked verification periods
- Immutable employment records on-chain