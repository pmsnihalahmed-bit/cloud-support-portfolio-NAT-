This README should present the project as a **Cloud Support / AWS Networking project**, not just a Terraform deployment. It documents the architecture, networking decisions, security boundaries, implementation, and validation results.

# AWS NAT Instance & Bastion Host Architecture

A hands-on AWS networking project demonstrating how to build a secure VPC environment with public and private subnets, a Linux-based NAT instance, and a bastion host for controlled SSH access.

The infrastructure is provisioned using **Terraform**, while Linux networking tools are used to configure and validate outbound connectivity from private EC2 instances.

## Project Objectives

- Build a custom AWS VPC with public and private subnets.
- Configure Internet Gateway and route tables.
- Deploy a Linux NAT instance to provide outbound internet access to private instances.
- Configure a bastion host for secure SSH access to private EC2 instances.
- Implement IP forwarding and NAT masquerading using Linux networking.
- Validate network connectivity and understand packet flow.
- Practice infrastructure troubleshooting and root-cause analysis.

## Architecture

```
                         INTERNET
                            |
                     Internet Gateway
                            |
              +-------------+-------------+
              |                           |
        PUBLIC SUBNET               PUBLIC SUBNET
              |                           |
        Bastion Host                 NAT Instance
        (SSH Access)                 (NAT / Routing)
              |                           |
              | SSH                       | MASQUERADE
              |                           |
              v                           v
        +-------------------------------------+
        |             PRIVATE SUBNET          |
        |                                     |
        |           Private EC2               |
        |                                     |
        +-------------------------------------+
                         |
                  Private Route Table
                         |
                  0.0.0.0/0 → NAT
```

### Network Configuration

| Component           | CIDR / Configuration         |
| ------------------- | ---------------------------- |
| VPC                 | 10.0.0.0/16                  |
| Public Subnet       | 10.0.1.0/24                  |
| Private Subnet      | 10.0.2.0/24                  |
| Internet Gateway    | Attached to VPC              |
| Public Route Table  | 0.0.0.0/0 → IGW              |
| Private Route Table | 0.0.0.0/0 → NAT Instance ENI |
| NAT Instance        | Amazon Linux                 |
| Bastion Host        | Amazon Linux                 |
| Private Compute     | Amazon Linux                 |

## Architecture Components

### 1. VPC and Subnets

Created a custom VPC using the CIDR block `10.0.0.0/16`.

Two subnets were configured:

- Public subnet: Hosts the bastion and NAT instances.
- Private subnet: Hosts the private compute instance.

The private subnet does not have a direct route to the Internet Gateway.

### 2. Internet Gateway

An Internet Gateway is attached to the VPC.

The public route table contains:

```
Destination: 0.0.0.0/0
Target: Internet Gateway
```

This provides internet connectivity to eligible resources in the public subnet.

### 3. NAT Instance

A Linux EC2 instance is configured to function as a NAT router.

Its purpose is to allow private instances to initiate outbound internet connections without requiring public IP addresses.

Key configurations:

**Source/Destination Check**

```
source_dest_check = false
```

Disables AWS source/destination checking so the instance can forward traffic that is not directly addressed to it.

**IP Forwarding**

```
sudo sysctl -w net.ipv4.ip_forward=1
```

Enables packet forwarding at the Linux kernel level.

**IP Masquerading**

```
sudo iptables -t nat -A POSTROUTING \
  -o ens5 \
  -j MASQUERADE
```

Translates private source IP addresses into the NAT instance's outbound interface address.

**Private Route Table**

```
Destination: 0.0.0.0/0
Target: NAT Instance Network Interface
```

### 4. Bastion Host

A bastion host is deployed in the public subnet to provide controlled administrative access to private instances.

Security configuration:

- SSH access restricted to the administrator's public IP.
- Uses an EC2 key pair.
- Private EC2 accepts SSH connections from the bastion security group.
- Private EC2 does not allow direct SSH access from the public internet.

SSH access is configured locally using `~/.ssh/config`.

Example:

```
Host project1-bastion
    HostName <BASTION_PUBLIC_IP>
    User ec2-user
    IdentityFile ~/.ssh/project1-nat
    IdentitiesOnly yes

Host project1-private
    HostName <PRIVATE_EC2_PRIVATE_IP>
    User ec2-user
    IdentityFile ~/.ssh/project1-nat
    IdentitiesOnly yes
    ProxyJump project1-bastion
```

Connect to the private instance using:

```
ssh project1-private
```

### 5. Private EC2 Instance

The private compute instance:

- Has no public IP address.
- Resides in the private subnet.
- Accepts SSH connections from the bastion security group.
- Uses the NAT instance for outbound internet connectivity.

## Traffic Flow

### Administrative Access

```
Local Machine
     |
     | SSH
     v
Bastion Host
     |
     | SSH / ProxyJump
     v
Private EC2
```

### Outbound Internet Access

```
Private EC2
     |
     v
Private Route Table
     |
     v
NAT Instance
     |
     v
Linux IP Forwarding
     |
     v
IP Masquerading
     |
     v
Internet Gateway
     |
     v
Internet
```

The NAT instance provides outbound connectivity. It does not provide direct inbound SSH access to the private instance.

## Technologies Used

| Technology       | Purpose                              |
| ---------------- | ------------------------------------ |
| AWS VPC          | Network isolation                    |
| EC2              | Compute resources                    |
| Internet Gateway | Public internet connectivity         |
| Route Tables     | Network traffic routing              |
| NAT Instance     | Private subnet outbound connectivity |
| Elastic IP       | Stable public IP for NAT             |
| Security Groups  | Instance-level traffic control       |
| Terraform        | Infrastructure as Code               |
| Linux            | NAT configuration and administration |
| iptables         | Packet translation                   |
| SSH / ProxyJump  | Secure remote administration         |
| Git / GitHub     | Version control                      |

## Validation and Testing

The architecture was validated through the following checks.

### 1. SSH Access

Verified that:

- Direct SSH access from the local machine to private EC2 is blocked.
- SSH access through the bastion works.
- SSH ProxyJump provides access using a local SSH configuration file.

### 2. Linux IP Forwarding

Command:

```
sysctl net.ipv4.ip_forward
```

Expected result:

```
net.ipv4.ip_forward = 1
```

### 3. NAT Masquerading

Command:

```
sudo iptables -t nat -L POSTROUTING -n -v
```

Verified that the MASQUERADE rule exists and that packet and byte counters increase when the private instance initiates outbound connections.

### 4. Public IP Verification

From the private EC2 instance:

```
curl -4 https://checkip.amazonaws.com
```

The returned public IP should match the NAT instance's Elastic IP.

### 5. Internet Connectivity

```
curl -I https://example.com
```

This checks outbound HTTP connectivity from the private instance.

## Terraform Management

Infrastructure is managed using Terraform.

Common commands:

```
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

Inspect deployed resources:

```
terraform state list
```

Review infrastructure changes before applying them.

## Repository Structure

```
project-1-nat/
│
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfstate
│
└── README.md
```

*The structure above represents the intended organization. Keep Terraform state files and other sensitive files out of Git.*

## Learning Outcomes

Through this project, I gained practical experience with:

- AWS VPC networking and subnet design.
- Public and private network architectures.
- AWS route tables and Internet Gateways.
- Linux-based NAT configuration.
- IP forwarding and packet masquerading.
- AWS security groups and network access control.
- Bastion host architecture and SSH ProxyJump.
- Terraform resource management and infrastructure provisioning.
- Validating network connectivity using Linux commands.

## Future Improvements

- Implement controlled failure scenarios for network troubleshooting.
- Diagnose routing, IP forwarding, NAT and DNS failures.
- Document root-cause analysis and recovery procedures.
- Improve Terraform modularity and resource organization.
- Automate NAT configuration using cloud-init or user data.
- Explore AWS Systems Manager Session Manager for administrative access.

## Author

**Nihal**

Cloud Infrastructure and DevOps Learner

GitHub: [https://github.com/pmsnihalahmed-bit]
