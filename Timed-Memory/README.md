# TimeLegacy: Decentralized Time-Locked Memory Preservation System

## Overview

TimeLegacy is a blockchain-based smart contract platform that enables users to create immutable digital time capsules. These capsules remain locked until a predetermined block height is reached, at which point they automatically become accessible. The system supports both public discovery mechanisms and private encrypted memories with designated recipient access controls.

## Core Concept

The contract allows users to preserve digital memories, messages, or content on the blockchain with a time-lock mechanism. Content remains inaccessible until the specified unlock period has elapsed, creating a digital time capsule effect. This can be used for various purposes including legacy planning, future message delivery, and community-driven memory preservation.

## Key Features

### Time-Locked Content
- Configurable unlock periods measured in block heights
- Automatic unlocking when the blockchain reaches the specified height
- Immutable once created - capsules cannot be altered after creation

### Dual Visibility Modes
- **Public Capsules**: Discoverable by anyone after unlock period expires
- **Private Capsules**: Only accessible to creator and optionally designated recipients

### Access Control
- Designated viewer functionality for private capsules
- Creator-only administrative controls
- Access logging to track when capsules are opened

### Discovery Mechanism
- Random discovery algorithm for public capsules
- Pseudo-random generation using linear congruential generator
- Multiple search attempts to maximize discovery probability

### Resource Management
- Per-user storage quotas (default 127 capsules per user)
- System-wide configuration parameters
- Configurable lock period boundaries

### Comprehensive Metadata
- Title and description fields
- Content type classification
- Creation timestamp tracking
- Content hash for verification

## Technical Architecture

### Storage Structure

The contract uses multiple maps to store capsule data efficiently:

**Core Capsule Properties:**
- `capsule-creator`: Maps capsule ID to creator address
- `encrypted-content-reference`: Stores content hash/reference
- `unlock-block-height`: Target block for automatic unlocking
- `private-visibility-flag`: Public/private status
- `access-history-flag`: Tracks if capsule has been accessed
- `designated-recipient`: Stores viewer address for private capsules
- `recipient-specified-flag`: Indicates if recipient is set
- `capsule-active-status`: Active/inactive state

**Metadata:**
- `capsule-title`: Display title (max 256 chars)
- `capsule-description`: Detailed description (max 1024 chars)
- `media-content-type`: Content format type (max 64 chars)
- `creation-block-height`: Block height at creation

**User Tracking:**
- `user-owned-capsules`: List of capsule IDs per user (max 127)

### System Configuration

Default parameters (modifiable by contract owner):
- Minimum lock period: 1 block
- Maximum lock period: 52,560 blocks (approximately 1 year)
- Capsules per user limit: 127

## Public Functions

### Creating Capsules

#### create-memory-capsule
Creates a new time-locked capsule with full metadata.

**Parameters:**
- `content-hash` (string-ascii 256): Reference to stored content
- `title` (string-ascii 256): Display title
- `description` (string-ascii 1024): Detailed description
- `content-type` (string-ascii 64): Media/content format
- `lock-duration-blocks` (uint): Number of blocks until unlock
- `is-private-mode` (bool): Private or public visibility
- `viewer-address` (principal): Designated recipient (if applicable)
- `has-designated-viewer` (bool): Whether recipient is specified

**Returns:** Capsule ID (uint)

**Validation:**
- Lock duration must be within min/max bounds
- All text fields must be non-empty
- User must not exceed capsule quota
- Recipient address cannot be burn address if specified

### Accessing Capsules

#### unlock-memory-capsule
Attempts to unlock and access a capsule.

**Parameters:**
- `capsule-id` (uint): ID of capsule to unlock

**Returns:** Success boolean

**Access Rules:**
- Time lock must have expired
- For private capsules: caller must be creator or designated recipient
- For public capsules: any user can access after unlock
- Access is logged for non-creator viewers

### Discovery

#### discover-random-capsule
Discovers a random publicly accessible capsule.

**Returns:** Capsule ID (uint)

**Behavior:**
- Performs five search attempts at different offsets
- Only returns unlocked, active, public capsules
- Uses pseudo-random number generation for variety

### Management

#### deactivate-capsule
Removes a capsule from discovery (creator only).

**Parameters:**
- `capsule-id` (uint): Capsule to deactivate

#### reset-access-history
Clears the access log for a capsule (creator only).

**Parameters:**
- `capsule-id` (uint): Capsule to reset

## Read-Only Functions

### Information Retrieval

#### retrieve-capsule-details
Gets complete capsule information including metadata.

**Parameters:**
- `capsule-id` (uint): Target capsule

**Returns:** Object containing capsule record and metadata

**Enforces:** Time locks and access controls

#### query-lock-status
Checks unlock status and remaining time.

**Parameters:**
- `capsule-id` (uint): Target capsule

**Returns:** Object with unlock status and blocks remaining

#### query-user-capsule-list
Gets all capsule IDs created by a user.

**Parameters:**
- `user-address` (principal): Target user

**Returns:** List of capsule IDs

#### query-total-capsules
Returns total number of capsules in system.

#### get-discoverable-capsule
Checks if specific capsule is discoverable.

**Parameters:**
- `capsule-id` (uint): Target capsule

**Returns:** Capsule data if discoverable, none otherwise

### Configuration Queries

- `query-minimum-lock-period`: Returns minimum lock duration
- `query-maximum-lock-period`: Returns maximum lock duration
- `query-user-quota-limit`: Returns per-user capsule limit
- `query-system-configuration`: Returns all config parameters

## Administrative Functions

Only callable by contract owner.

### update-minimum-lock-period
Updates minimum allowed lock duration.

**Parameters:**
- `new-minimum` (uint): New minimum in blocks

**Validation:** Must be positive and less than or equal to maximum

### update-maximum-lock-period
Updates maximum allowed lock duration.

**Parameters:**
- `new-maximum` (uint): New maximum in blocks

**Validation:** Must be greater than or equal to minimum

### update-user-quota-limit
Updates per-user capsule limit.

**Parameters:**
- `new-quota` (uint): New quota (1-127)

### configure-system-parameters
Atomically updates all system parameters.

**Parameters:**
- `new-min` (uint): New minimum lock period
- `new-max` (uint): New maximum lock period
- `new-quota` (uint): New user quota

## Error Codes

- `ERR-UNAUTHORIZED (100)`: Caller lacks required permissions
- `ERR-CAPSULE-ALREADY-OPENED (101)`: Capsule already accessed
- `ERR-TIME-LOCK-ACTIVE (102)`: Unlock period not yet elapsed
- `ERR-CAPSULE-NOT-FOUND (103)`: Capsule does not exist or is inactive
- `ERR-ACCESS-DENIED (104)`: Caller not authorized to access capsule
- `ERR-INVALID-INPUT (105)`: Input parameters invalid
- `ERR-NOT-CAPSULE-OWNER (106)`: Only creator can perform action
- `ERR-NO-DISCOVERABLE-CAPSULES (107)`: No public capsules available
- `ERR-QUOTA-EXCEEDED (108)`: User has reached capsule limit
- `ERR-REQUIRED-FIELD-EMPTY (109)`: Required field contains no data
- `ERR-INVALID-RECIPIENT (110)`: Invalid recipient address
- `ERR-PARAMETER-OUT-OF-RANGE (111)`: Parameter outside allowed range

## Use Cases

### Personal Legacy Planning
Create time-locked messages to be delivered to family members in the future.

### Community Time Capsules
Public capsules that can be discovered by future community members, preserving collective memories.

### Delayed Message Delivery
Send messages that will only become readable after a specific time period.

### Educational Projects
Create historical records that unlock at predetermined intervals for educational purposes.

### Digital Inheritance
Store important information with designated recipients who can access it after a time delay.

## Security Considerations

### Immutability
Once created, capsule content cannot be modified. Ensure all information is correct before creation.

### Content Storage
The contract stores content hashes, not actual content. Store full content off-chain (IPFS, Arweave, etc.) and reference via hash.

### Access Control
Private capsules enforce strict access control. Only creators and designated recipients can access after unlock.

### Time Lock Enforcement
No mechanism exists to unlock capsules early. Plan lock durations carefully.

### Quota Management
Users have limited capsule creation capacity. Consider this when designing applications.

## Best Practices

### Content Hash Generation
Use cryptographic hash functions (SHA-256, SHA-3) for content references to ensure integrity.

### Lock Duration Planning
Consider block production rate when setting lock durations. On Stacks, blocks are produced approximately every 10 minutes.

### Recipient Verification
When creating private capsules with recipients, verify addresses carefully. Incorrect addresses cannot be corrected.

### Metadata Quality
Provide descriptive titles and detailed descriptions to enhance discoverability and context.

### Capsule Management
Regularly review created capsules and deactivate those no longer needed to maintain quota availability.