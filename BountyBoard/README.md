# BountyBoard

A decentralized task reward system built on Stacks blockchain, enabling transparent bounty management and reward distribution secured by Bitcoin's proof-of-work.

## Overview

BountyBoard provides a trustless platform for creating bounty campaigns, posting tasks, and rewarding contributors. Using quadratic funding mechanisms, the platform ensures fair reward distribution that favors broad community participation over large individual claims.

## Features

- **Bounty Campaigns**: Create time-bound campaigns for task completion
- **Prize Pool Management**: Aggregate community funds for reward distribution
- **Task Posting**: Define specific tasks with requirements and goals
- **Quadratic Rewards**: Fair distribution mechanism that rewards participation
- **Claim Tracking**: Immutable history of all task claims and completions
- **Transparent Payouts**: On-chain verification of reward distribution

## How It Works

BountyBoard uses a quadratic funding approach where:
- Sponsors create campaigns and fund prize pools
- Contributors post tasks and submit claims
- Final rewards = Direct claims + Prize pool bonus
- Bonus uses `sqrt(claimant_count)` to favor collaborative tasks
- Prevents single large claims from dominating rewards

## Smart Contract Functions

### Public Functions

#### `create-bounty-campaign`
Launch a new bounty campaign for task completion.

```clarity
(create-bounty-campaign 
    (name (string-ascii 50))
    (details (string-ascii 500))
    (duration-blocks uint))
```

**Parameters:**
- `name`: Campaign identifier/title
- `details`: Campaign description and goals
- `duration-blocks`: Length of campaign in Stacks blocks

**Returns:** Campaign ID (uint)

#### `fund-prize-pool`
Contribute STX to the campaign prize pool.

```clarity
(fund-prize-pool (campaign-id uint) (amount uint))
```

**Parameters:**
- `campaign-id`: Target bounty campaign
- `amount`: STX amount to contribute (in micro-STX)

#### `post-task`
Create a task within a bounty campaign.

```clarity
(post-task
    (campaign-id uint)
    (name (string-ascii 50))
    (details (string-ascii 500)))
```

**Parameters:**
- `campaign-id`: Campaign to add task to
- `name`: Task title
- `details`: Task requirements and deliverables

**Returns:** Task ID (uint)

#### `submit-claim`
Claim completion of a task with proof of work.

```clarity
(submit-claim (campaign-id uint) (task-id uint) (amount uint))
```

**Parameters:**
- `campaign-id`: Campaign containing the task
- `task-id`: Task being claimed
- `amount`: STX claim amount (work valuation)

**Access:** One claim per claimant per task

#### `finalize-bounty-campaign`
Close campaign and enable reward collection.

```clarity
(finalize-bounty-campaign (campaign-id uint))
```

**Access:** Campaign sponsor only

#### `collect-reward`
Claim earned rewards for completed task.

```clarity
(collect-reward (campaign-id uint) (task-id uint))
```

**Access:** Task assignee only

#### `update-commission-rate`
Adjust platform commission rate (admin only).

```clarity
(update-commission-rate (new-rate uint))
```

**Access:** Contract deployer only

### Read-Only Functions

#### `get-bounty-campaign`
Retrieve complete campaign information.

```clarity
(get-bounty-campaign (campaign-id uint))
```

#### `get-task`
Get detailed task data.

```clarity
(get-task (campaign-id uint) (task-id uint))
```

#### `get-claim-record`
Check specific claim details.

```clarity
(get-claim-record (campaign-id uint) (task-id uint) (claimant principal))
```

#### `get-campaign-counter`
Get total number of campaigns created.

```clarity
(get-campaign-counter)
```

#### `get-task-count`
Get number of tasks in a campaign.

```clarity
(get-task-count (campaign-id uint))
```

#### `calculate-bonus-payout`
Calculate prize pool bonus for a task.

```clarity
(calculate-bonus-payout (campaign-id uint) (task-id uint))
```

## Use Cases

- **Open Source Development**: Bug bounties and feature requests
- **Content Creation**: Article writing and video production
- **Design Work**: Logo design and UI/UX projects
- **Research Tasks**: Data collection and analysis
- **Community Building**: Moderation and engagement activities
- **Testing & QA**: Software testing and bug reporting

## Quadratic Reward Formula

BountyBoard uses quadratic funding to incentivize collaboration:

```
Prize Bonus = sqrt(claimant_count) × base_amount
Total Reward = Direct Claims + Prize Bonus
```

This formula:
- Rewards tasks with multiple contributors
- Encourages collaboration over competition
- Distributes rewards more equitably
- Incentivizes community participation

## Error Codes

- `u100`: Deployer-only operation
- `u101`: Campaign or task not found
- `u102`: Already exists
- `u103`: Invalid amount
- `u104`: Campaign not active
- `u105`: Campaign has expired
- `u106`: Already claimed
- `u107`: Unauthorized action

## Getting Started

### Prerequisites

- Stacks blockchain access
- Clarity development environment
- Stacks wallet with STX for participation

### Deployment

```bash
clarinet contract deploy bounty-board
```

### Example Workflow

```clarity
;; 1. Create bounty campaign
(contract-call? .bounty-board create-bounty-campaign 
    "Q1 2025 Development" 
    "Bounties for core feature development and bug fixes" 
    u1440) ;; ~10 days

;; 2. Fund prize pool
(contract-call? .bounty-board fund-prize-pool u1 u50000000000) ;; 50,000 STX

;; 3. Post task
(contract-call? .bounty-board post-task 
    u1 
    "Implement dark mode" 
    "Add dark mode toggle with theme persistence")

;; 4. Submit claim
(contract-call? .bounty-board submit-claim u1 u1 u10000000) ;; 10 STX

;; 5. Finalize after campaign ends
(contract-call? .bounty-board finalize-bounty-campaign u1)

;; 6. Collect reward
(contract-call? .bounty-board collect-reward u1 u1)
```

## Security Considerations

- All claims are permanently recorded on blockchain
- One claim per wallet per task prevents duplicate claims
- Quadratic formula reduces impact of single large claims
- Sponsors can only finalize after expiry block
- Only assignees can collect task rewards
- Prize pool secured in contract until finalization

## Architecture

BountyBoard uses efficient data structures:
- **bounty-campaigns**: Campaign metadata and state
- **tasks**: Task details and claim tallies
- **claim-records**: Individual claim history
- **task-counter**: Efficient task tracking

## Best Practices

- **Campaign Duration**: Allow sufficient time for task completion
- **Prize Pool**: Size pool appropriately for expected participation
- **Task Definition**: Provide clear requirements and deliverables
- **Claim Amount**: Value work appropriately vs. total budget
- **Communication**: Use off-chain channels for coordination
