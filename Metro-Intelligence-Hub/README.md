# Smart City Data Marketplace

A decentralized marketplace for buying and selling smart city data streams and datasets built on the Stacks blockchain using Clarity smart contracts.

## Overview

The Smart City Data Marketplace enables data providers to monetize their smart city data while allowing buyers to purchase access to various datasets. The platform implements escrow-based payments, dispute resolution, provider verification, and a rating system to ensure trust and quality.

## Features

### Core Functionality
- Create and manage data listings with metadata
- Purchase time-based access to datasets
- Escrow-based payment system with dispute resolution
- Provider verification and reputation tracking
- Buyer and provider profiles
- Data access management and revocation
- Rating and review system
- Category-based organization
- Platform fee management

### Security Features
- Input validation for all parameters
- Escrow lock period (144 blocks minimum)
- Self-purchase prevention
- Access expiration management
- Owner-only administrative functions
- Dispute resolution mechanism

## Contract Architecture

### Constants
- Platform fee percentage: 2.5% (250 basis points)
- Error codes: 100-114 for various validation failures
- Contract owner: Deployment address

### Data Structures

#### Data Listings
Stores information about available datasets including:
- Provider details
- Title, description, and category
- Pricing and revenue tracking
- Data hash and metadata URI
- Active status and expiration
- Rating metrics

#### Access Control
Tracks buyer access to purchased datasets:
- Purchase timestamp
- Access key (data hash)
- Active status
- Expiration block height

#### User Profiles
- Provider profiles: Listings, sales, revenue, reputation, verification status
- Buyer profiles: Purchase history and spending

#### Additional Maps
- Ratings and reviews
- Category statistics
- Disputes and resolution
- Escrow holdings

## Public Functions

### Data Listing Management

#### create-data-listing
Creates a new data listing on the marketplace.

Parameters:
- title (string-ascii 100): Listing title
- description (string-utf8 500): Detailed description
- category (string-ascii 50): Data category
- price (uint): Price in microSTX
- data-hash (buff 32): Hash of the data
- metadata-uri (string-ascii 256): URI to metadata
- duration (uint): Listing duration in blocks

Returns: Listing ID

#### update-listing-status
Activates or deactivates a listing.

Parameters:
- listing-id (uint): ID of the listing
- is-active (bool): New status

Returns: Success boolean

#### update-listing-price
Updates the price of an active listing.

Parameters:
- listing-id (uint): ID of the listing
- new-price (uint): New price in microSTX

Returns: Success boolean

#### extend-listing-duration
Extends the expiration time of a listing.

Parameters:
- listing-id (uint): ID of the listing
- additional-blocks (uint): Blocks to add to expiration

Returns: Success boolean

### Purchase and Access

#### purchase-data-access
Purchases access to a data listing.

Parameters:
- listing-id (uint): ID of the listing to purchase
- access-duration (uint): Duration of access in blocks

Returns: Success boolean

Process:
1. Validates listing is active and not expired
2. Transfers payment to contract escrow
3. Grants access to buyer
4. Updates statistics for provider, buyer, and category

#### release-escrow
Releases escrowed funds to the provider after lock period.

Parameters:
- listing-id (uint): ID of the listing
- buyer (principal): Buyer's address

Returns: Success boolean

Requirements:
- Must be called by the provider
- Minimum 144 blocks must have passed since purchase
- Splits payment between provider and platform fee

#### revoke-access
Revokes a buyer's access to a dataset.

Parameters:
- listing-id (uint): ID of the listing
- buyer (principal): Buyer's address to revoke

Returns: Success boolean

### Ratings and Reviews

#### rate-data-listing
Submits a rating and review for a purchased dataset.

Parameters:
- listing-id (uint): ID of the listing
- rating (uint): Rating from 1-5
- review (string-utf8 256): Review text

Returns: Success boolean

Requirements:
- Buyer must have active access
- One rating per buyer per listing
- Updates listing's average rating

### Dispute Management

#### create-dispute
Creates a dispute for a purchase.

Parameters:
- listing-id (uint): ID of the listing
- reason (string-utf8 500): Dispute reason

Returns: Dispute ID

#### resolve-dispute
Resolves a dispute (owner only).

Parameters:
- dispute-id (uint): ID of the dispute
- resolution (string-utf8 500): Resolution details
- refund-buyer (bool): Whether to refund the buyer

Returns: Success boolean

### Administrative Functions

#### verify-provider
Verifies a data provider (owner only).

Parameters:
- provider (principal): Provider's address

Returns: Success boolean

#### update-platform-fee
Updates the platform fee percentage (owner only).

Parameters:
- new-fee (uint): New fee in basis points (max 1000 = 10%)

Returns: Success boolean

#### withdraw-platform-revenue
Withdraws accumulated platform fees (owner only).

Parameters:
- amount (uint): Amount to withdraw in microSTX

Returns: Success boolean

## Read-Only Functions

### Data Retrieval
- get-data-listing: Retrieve listing details
- get-data-access: Check buyer's access status
- get-provider-profile: Get provider information
- get-buyer-profile: Get buyer information
- get-rating: Retrieve a specific rating
- get-category-stats: Get category statistics
- get-dispute: Retrieve dispute details
- get-escrow: Check escrow status

### Status Checks
- has-access: Check if buyer has active access
- is-listing-active: Check if listing is active
- calculate-platform-fee: Calculate fee for an amount

### Platform Statistics
- get-platform-fee: Current platform fee percentage
- get-total-revenue: Total platform revenue
- get-listing-count: Total number of listings
- get-total-transactions: Total number of transactions