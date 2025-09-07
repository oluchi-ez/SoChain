# SoChain

SoChain is a decentralized social media platform built on Clarity, designed to be censorship-resistant while supporting monetization, user engagement, and community-driven growth. It ensures fairness, transparency, and ownership for both users and creators.

---

## Features

### User System

* **Register & Manage Profiles** – Users can create profiles with a username, display name, bio, and optional avatar.
* **Follow & Unfollow** – Build networks by following and unfollowing other users, with automatic follower/following count updates.
* **Active User Validation** – Only active accounts can engage, preventing suspended or banned accounts from interacting.

### Content Creation

* **Post System** – Users can publish posts with text content, replies, and visibility options (public, followers-only, private).
* **Interaction** – Supports likes, unlikes, replies, and bookmarking.
* **Monetization** – Posts can be marked as premium and eligible for tipping.

### Engagement & Notifications

* **Notifications** – Delivered for follows, likes, replies, tips, and mentions.
* **Mark Read** – Users can mark notifications as read for better organization.
* **Safe Content Limits** – Enforced string and content length checks for all inputs.

### Monetization

* **Tipping System** – Users can send tips in STX to other users or directly to posts.
* **Platform Fees** – A small percentage is deducted and sent to the platform’s fee recipient.
* **Configurable Settings** – Admin can update platform fee percentage and minimum tip amount.

### Security & Validation

* **Comprehensive Input Validation** – Ensures correct username, bio, display name, and content formatting.
* **Authorization Checks** – Only the account owner can update their profile or send transactions.
* **Underflow Protection** – Follower, following, and like counts cannot go below zero.

---

## Data Structures

* **User Profiles** – Stores account information and activity stats.
* **Follows** – Tracks relationships between users.
* **Posts** – Contains post details, replies, likes, and monetization data.
* **Post Interactions** – Stores per-user actions (like, bookmark).
* **Notifications** – Manages engagement events and alerts.

---

## Key Functions

### Public Functions

* `register-user` – Register a new profile.
* `update-profile` – Update display name, bio, or avatar.
* `follow-user` / `unfollow-user` – Manage user connections.
* `create-post` – Create new content, with replies and visibility control.
* `like-post` / `unlike-post` – Like or remove a like from a post.
* `send-tip` – Send STX tips to users or posts.
* `mark-notification-read` – Mark a notification as read.

### Admin Functions

* `update-platform-fee` – Adjust platform fee percentage (max 10%).
* `update-min-tip-amount` – Set the minimum allowed tip.

### Read-Only Functions

* `get-user-profile` – Retrieve profile by user ID.
* `get-post` – Fetch details of a post.
* `is-following` – Check if one user follows another.
* `get-post-interaction` – Retrieve a user’s interaction with a post.
* `get-notification` – Retrieve a notification by ID.
* `get-next-post-id` / `get-next-notification-id` – View upcoming ID counters.
* `get-platform-fee` / `get-min-tip-amount` – View current fee settings.
* `get-contract-balance` – Check the STX balance held by the contract.

---

## Error Codes

* **401** – Unauthorized
* **402** – Insufficient funds
* **403** – Forbidden action (suspended/banned account, restricted action)
* **404** – Not found
* **409** – Already exists
* **422** – Invalid amount
* **400** – Invalid input

---

## Summary

SoChain enables a decentralized, censorship-resistant social experience with monetization built in. Users own their data, creators can earn directly, and interactions are secure and transparent. It balances **social engagement, financial empowerment, and platform integrity** through smart contract logic.
