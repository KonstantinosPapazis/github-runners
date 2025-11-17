# EC2-Based Runners (Cost Optimization Alternative)

If ECS Fargate costs are a concern, consider deploying runners on EC2 instances with Auto Scaling Groups. This can be significantly cheaper for always-on runners.

## Cost Comparison

### ECS Fargate
- **Cost**: ~$0.04/vCPU-hour + $0.004/GB-hour
- **Example**: 2 runners, 1 vCPU, 2GB each, 24/7 = ~$60-70/month

### EC2 (t3.medium)
- **Cost**: ~$0.0416/hour = ~$30/month per instance
- **With Spot**: ~$0.0125/hour = ~$9/month per instance (70% savings)
- **Example**: 2 runners on Spot = ~$18/month

## EC2 Deployment Architecture

```
Auto Scaling Group (per team)
├── Launch Template
│   ├── AMI: GitHub Runner AMI (custom or marketplace)
│   ├── Instance Type: t3.medium (or appropriate size)
│   ├── User Data: Runner registration script
│   └── IAM Role: EC2 permissions
├── Min Size: 1 (always-on)
├── Max Size: 10 (auto-scale)
└── Target Tracking: Scale on CPU/Memory
```

## Benefits

1. **Lower Cost**: Especially with Spot Instances
2. **Persistent Runners**: Runners stay registered (no token refresh needed)
3. **More Control**: Full EC2 instance control
4. **Spot Savings**: Up to 90% cost reduction

## Trade-offs

1. **EC2 Management**: Need to manage instances (vs serverless Fargate)
2. **Spot Interruptions**: Runners can be terminated (mitigated with min capacity)
3. **Scaling Speed**: Slower than Fargate (instance launch time)
4. **Setup Complexity**: More configuration needed

## When to Use EC2 vs ECS

### Use ECS Fargate If:
- ✅ You want serverless (no EC2 management)
- ✅ You need fast scaling
- ✅ You prefer container-based approach
- ✅ Cost is acceptable

### Use EC2 If:
- ✅ Cost optimization is critical
- ✅ You want persistent runners (no token refresh)
- ✅ You can tolerate Spot interruptions
- ✅ You're comfortable managing EC2

## Implementation

Would you like me to create Terraform configuration for EC2-based runners? It would include:
- Auto Scaling Groups per team
- Launch templates with runner registration
- Spot instance support
- Team isolation via security groups
- CloudWatch monitoring

Let me know if you'd like to explore this option!

