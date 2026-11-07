# NT548 – Bài tập thực hành 01

### Dùng Terraform và CloudFormation để quản lý và triển khai hạ tầng AWS

**Nhóm thực hiện (4 thành viên):**

| STT | Họ và tên | MSSV |
|---|---|---|
| 1 | Đào Quốc Huy | 24520655 |
| 2 | _(chờ nhập)_ | _(chờ nhập)_ |
| 3 | _(chờ nhập)_ | _(chờ nhập)_ |
| 4 | _(chờ nhập)_ | _(chờ nhập)_ |

## 1. Giới thiệu

Project triển khai **cùng một kiến trúc mạng trên AWS bằng hai công cụ Infrastructure as Code**:

- **Terraform** (thư mục `Terraform/`): các dịch vụ được viết dưới dạng module.
- **CloudFormation** (thư mục `CloudFormation/`): template triển khai cùng kiến trúc.

Môi trường: tài khoản AWS, region **`us-east-1`**.

## 2. Kiến trúc

```mermaid
flowchart TB
    Internet((Internet))
    subgraph VPC["VPC 10.0.0.0/16"]
        IGW[Internet Gateway]
        subgraph PUB["Public subnet 10.0.1.0/24 (us-east-1a)"]
            PUBEC2["Public EC2<br/>SSH chỉ từ my_ip"]
            NAT["NAT Gateway<br/>+ Elastic IP"]
        end
        subgraph PRI["Private subnet 10.0.2.0/24 (us-east-1a)"]
            PRIEC2["Private EC2<br/>không có public IP"]
        end
    end
    Internet <--> IGW
    IGW <--> PUBEC2
    NAT --> IGW
    PUBEC2 -- "SSH (22)" --> PRIEC2
    PRIEC2 -- "0.0.0.0/0" --> NAT
```

| Thành phần | Mô tả |
|---|---|
| VPC | CIDR `10.0.0.0/16` |
| Public subnet | `10.0.1.0/24`, tự cấp public IP cho instance |
| Private subnet | `10.0.2.0/24`, không cấp public IP |
| Internet Gateway | Kết nối public subnet với Internet |
| Default Security Group | Security Group mặc định của VPC, không có rule inbound |
| NAT Gateway + Elastic IP | Đặt ở public subnet, cho private subnet ra Internet |
| Route table public | `0.0.0.0/0` → Internet Gateway |
| Route table private | `0.0.0.0/0` → NAT Gateway |
| Public EC2 | Ubuntu 24.04, `t3.micro`, nằm ở public subnet |
| Private EC2 | Ubuntu 24.04, `t3.micro`, nằm ở private subnet |
| Security Group (public EC2) | Chỉ cho SSH (22) từ IP của người dùng (`my_ip`) |
| Security Group (private EC2) | Chỉ cho SSH (22) từ Security Group của public EC2 |

## 3. Đối chiếu yêu cầu của đề bài

| Yêu cầu của đề | Module Terraform | Test case |
|---|---|---|
| VPC: public/private subnet, Internet Gateway, Default Security Group | `module/vpc` | TC2, TC3, TC4, TC7 |
| Route Tables: public → IGW, private → NAT | `module/route_tables` | TC6 |
| NAT Gateway | `module/nat` | TC5, TC12 |
| EC2: public truy cập từ Internet, private chỉ truy cập từ public | `module/ec2` (dùng cho cả hai instance) | TC8 đến TC13 |
| Security Groups: public chỉ SSH từ IP cụ thể, private chỉ nhận từ public EC2 | `module/security_group` | TC7, TC14 |

## 4. Cấu trúc thư mục

```
.
├── .gitignore
├── README.md
├── Terraform/
│   ├── main.tf                    # Gọi các module
│   ├── variables.tf               # Khai báo biến
│   ├── outputs.tf                 # Giá trị xuất ra sau khi apply
│   ├── providers.tf               # Cấu hình provider AWS
│   ├── terraform.tfvars.example   # File mẫu, copy thành terraform.tfvars
│   ├── .terraform.lock.hcl        # Khóa phiên bản provider
│   └── module/
│       ├── vpc/                   # VPC, subnet, Internet Gateway, Default SG
│       ├── nat/                   # Elastic IP và NAT Gateway
│       ├── route_tables/          # Route table và association
│       ├── security_group/        # Security Group cho public/private EC2
│       └── ec2/                   # EC2 instance
└── CloudFormation/                # Template CloudFormation (cùng kiến trúc)
```

## 5. Yêu cầu

- [Terraform](https://developer.hashicorp.com/terraform/install) `>= 1.5.0` (provider `hashicorp/aws ~> 5.0`)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) v2
- Tài khoản AWS (nên dùng IAM user có quyền tạo VPC, EC2, NAT Gateway, không dùng root), region **`us-east-1`**
- OpenSSH client (có sẵn trên Windows 10/11, Linux, macOS)

## 6. Chuẩn bị (dùng chung cho cả Terraform và CloudFormation)

### 6.1. Cấu hình credentials AWS

Lấy Access Key cho IAM user trên Console: **IAM** → **Users** → chọn user → tab **Security credentials** → **Create access key** → chọn use case **Command Line Interface (CLI)**. Lưu lại `Access key ID` và `Secret access key` (Secret chỉ hiện một lần).

Chạy `aws configure` rồi nhập (copy tay từng giá trị) khi được hỏi:

```powershell
aws configure
```

```text
AWS Access Key ID [None]: <access-key-id>
AWS Secret Access Key [None]: <secret-access-key>
Default region name [None]: us-east-1
Default output format [None]: json
```

Kiểm tra:

```powershell
aws sts get-caller-identity
```

> Không commit Access Key lên Git. Nếu lỡ lộ key, vào IAM vô hiệu hóa và tạo key mới.

### 6.2. Tạo Key Pair

Key Pair dùng để SSH vào EC2. Tạo trên Console, **đúng region `us-east-1`**: EC2 → **Key Pairs** → **Create key pair**.

- Name: `lab01-key`
- Type: `RSA`, định dạng `.pem`

Lưu file `lab01-key.pem` cẩn thận (AWS chỉ cho tải một lần). Trên Windows, chỉnh quyền file để SSH không báo lỗi:

```powershell
icacls lab01-key.pem /inheritance:r /grant:r "$($env:USERNAME):(R)"
```

> Không commit file `.pem` lên Git (đã có trong `.gitignore`).

### 6.3. Lấy IP public của bạn

Mở trang web **What Is My IP** (ví dụ https://whatismyipaddress.com hoặc https://whatismyip.com) bằng trình duyệt trên chính máy sẽ SSH vào EC2, rồi copy địa chỉ **IPv4**.

Dùng IP này dạng `x.x.x.x/32` cho tham số `my_ip`. Nếu đang bật VPN thì IP sẽ là IP của VPN, hãy tắt VPN trước khi kiểm tra.

### 6.4. Clone repo

```powershell
git clone https://github.com/<username>/NT548-Lab1.git
cd NT548-Lab1
```

## 7. Triển khai bằng Terraform

```powershell
cd Terraform
Copy-Item terraform.tfvars.example terraform.tfvars
```

Sửa `terraform.tfvars`:

```hcl
region   = "us-east-1"
my_ip    = "x.x.x.x/32"   # IP lấy ở mục 6.3, giữ đuôi /32
key_name = "lab01-key"
```

Các biến còn lại (`ami_id`, `instance_type`, `vpc_cidr`, `public_subnet_cidr`, `private_subnet_cidr`) đã có giá trị mặc định trong `variables.tf`. AMI mặc định chỉ dùng được ở `us-east-1`.

Triển khai:

```powershell
terraform init
terraform validate
terraform plan
terraform apply
```

Gõ `yes` khi được hỏi. Xem các giá trị xuất ra (IP của các EC2...):

```powershell
terraform output
```

## 8. Triển khai bằng CloudFormation

```powershell
cd CloudFormation
```

Kiểm tra template hợp lệ:

```powershell
aws cloudformation validate-template --template-body file://<tên-template>.yaml --region us-east-1
```

Tạo stack (thay tên tham số cho khớp với template của bạn):

```powershell
aws cloudformation deploy `
  --template-file <tên-template>.yaml `
  --stack-name <tên-stack> `
  --region us-east-1 `
  --parameter-overrides MyIp=x.x.x.x/32 KeyName=lab01-key
```

Kiểm tra trạng thái stack (phải là `CREATE_COMPLETE`) và xem output:

```powershell
aws cloudformation describe-stacks --stack-name <tên-stack> --region us-east-1 --query "Stacks[0].[StackName,StackStatus]" --output table
aws cloudformation describe-stacks --stack-name <tên-stack> --region us-east-1 --query "Stacks[0].Outputs" --output table
```

> Nếu file tham số có chứa IP cá nhân thì không commit file đó lên Git (thêm vào `.gitignore`).

## 9. Truy cập EC2

AMI là Ubuntu nên user là **`ubuntu`**.

```powershell
# Public EC2
ssh -i C:\Users\Admin\Downloads\lab01-key.pem ubuntu@<public-ip>

# Private EC2 (nhảy qua Public EC2 bằng ProxyCommand)
ssh -i C:\Users\Admin\Downloads\lab01-key.pem -o ProxyCommand="ssh -i C:\Users\Admin\Downloads\lab01-key.pem -W %h:%p ubuntu@<public-ip>" ubuntu@<private-ip>
```

> Các lệnh SSH trong README dùng file key lưu tại `C:\Users\Admin\Downloads\lab01-key.pem`. Nếu bạn lưu key ở nơi khác thì đổi lại đường dẫn cho đúng.

## 10. Test cases

Kiểm tra từng dịch vụ đã được triển khai thành công. Bộ test case dùng chung cho cả hai công cụ vì cùng kiểm tra hạ tầng thực tế trên AWS.

> **Lưu ý:** lệnh lấy `$vpcId` bên dưới giả định chỉ có **một** VPC không phải default. Vì vậy hãy triển khai một công cụ, chạy test case, xóa hạ tầng, rồi mới triển khai công cụ còn lại.

**Chuẩn bị:**

```powershell
$region = "us-east-1"
$vpcId = aws ec2 describe-vpcs --region $region --filters "Name=is-default,Values=false" --query "Vpcs[0].VpcId" --output text
```

| TC | Dịch vụ | Kết quả mong đợi |
|---|---|---|
| TC1 | Mã IaC hợp lệ | Terraform: `validate` báo `Success`, `plan` báo `No changes`. CloudFormation: `validate-template` thành công, stack `CREATE_COMPLETE` |
| TC2 | VPC | CIDR `10.0.0.0/16`, state `available` |
| TC3 | Subnet | Public `10.0.1.0/24` (`MapPublicIpOnLaunch = True`), private `10.0.2.0/24` (`False`) |
| TC4 | Internet Gateway | Có IGW, trạng thái `available` |
| TC5 | NAT Gateway | State `available`, nằm ở public subnet, có Elastic IP |
| TC6 | Route table | Có `0.0.0.0/0` → IGW và `0.0.0.0/0` → NAT |
| TC7 | Security Group | Public SG: SSH chỉ từ `my_ip/32`. Private SG: SSH chỉ từ SG của public EC2. Default SG không có rule inbound |
| TC8 | EC2 | Public EC2 có public IP, private EC2 không có (`None`), đều `running` |
| TC9 | SSH vào Public EC2 | Đăng nhập được |
| TC10 | Internet từ Public EC2 | `curl` trả về chính public IP của Public EC2 |
| TC11 | SSH vào Private EC2 | Đăng nhập được qua Public EC2 (jump host) |
| TC12 | NAT hoạt động | `curl` từ Private EC2 trả về IP của NAT Gateway (khớp TC5) |
| TC13 | Test âm: Private EC2 | SSH trực tiếp từ máy cá nhân tới IP private bị timeout |
| TC14 | Test âm: IP lạ | SSH vào Public EC2 từ mạng khác (hotspot) bị timeout |

**Lệnh cho TC1 đến TC8:**

```powershell
# TC1 (Terraform)
terraform validate
terraform plan

# TC1 (CloudFormation)
aws cloudformation describe-stacks --stack-name <tên-stack> --region $region --query "Stacks[0].[StackName,StackStatus]" --output table

# TC2: VPC
aws ec2 describe-vpcs --region $region --vpc-ids $vpcId --query "Vpcs[].[VpcId,CidrBlock,State]" --output table

# TC3: Subnet
aws ec2 describe-subnets --region $region --filters "Name=vpc-id,Values=$vpcId" --query "Subnets[].[Tags[?Key=='Name']|[0].Value,SubnetId,CidrBlock,AvailabilityZone,MapPublicIpOnLaunch]" --output table

# TC4: Internet Gateway
aws ec2 describe-internet-gateways --region $region --filters "Name=attachment.vpc-id,Values=$vpcId" --query "InternetGateways[].[InternetGatewayId,Attachments[0].State]" --output table

# TC5: NAT Gateway
aws ec2 describe-nat-gateways --region $region --filter "Name=vpc-id,Values=$vpcId" --query "NatGateways[].[NatGatewayId,State,SubnetId,NatGatewayAddresses[0].PublicIp]" --output table

# TC6: Route table
aws ec2 describe-route-tables --region $region --filters "Name=vpc-id,Values=$vpcId" --query "RouteTables[].Routes[].[DestinationCidrBlock,GatewayId,NatGatewayId,State]" --output table

# TC7: Security Group
aws ec2 describe-security-groups --region us-east-1 --filters "Name=vpc-id,Values=$vpcId" --query "SecurityGroups[].{Name:GroupName,Inbound:IpPermissions[].{Port:FromPort,CIDR:IpRanges[].CidrIp,SourceSG:UserIdGroupPairs[].GroupId}}" --output yaml

# TC8: EC2
aws ec2 describe-instances --region $region --filters "Name=vpc-id,Values=$vpcId" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].[Tags[?Key=='Name']|[0].Value,InstanceId,State.Name,PublicIpAddress,PrivateIpAddress,SubnetId]" --output table
```

**Các bước cho TC9 đến TC14:**

```powershell
# TC9: SSH vào Public EC2
ssh -i C:\Users\Admin\Downloads\lab01-key.pem ubuntu@<public-ip>

# TC10: chạy bên trong Public EC2
curl -s https://checkip.amazonaws.com

# TC11: SSH vào Private EC2 qua Public EC2
ssh -i C:\Users\Admin\Downloads\lab01-key.pem -o ProxyCommand="ssh -i C:\Users\Admin\Downloads\lab01-key.pem -W %h:%p ubuntu@<public-ip>" ubuntu@<private-ip>

# TC12: chạy bên trong Private EC2
curl -s https://checkip.amazonaws.com

# TC13: test âm, chạy từ máy cá nhân, kết quả mong đợi: timeout
ssh -i C:\Users\Admin\Downloads\lab01-key.pem -o ConnectTimeout=10 ubuntu@<private-ip>

# TC14: test âm, chạy từ mạng khác (hotspot), kết quả mong đợi: timeout
# Trước tiên mở trang What Is My IP để xác nhận IP hiện tại khác my_ip
ssh -i C:\Users\Admin\Downloads\lab01-key.pem -o ConnectTimeout=10 ubuntu@<public-ip>
```

## 11. Bảo mật

- Public EC2 chỉ nhận SSH (port 22) từ **một IP duy nhất** (`my_ip/32`), không mở `0.0.0.0/0` cho inbound.
- Private EC2 **không có public IP** và chỉ nhận SSH từ **Security Group của Public EC2** (tham chiếu Security Group, không dùng dải IP).
- Private EC2 ra Internet thông qua NAT Gateway, không thể bị truy cập trực tiếp từ Internet.
- Default Security Group của VPC không có rule inbound nào.
- EC2 bắt buộc dùng **IMDSv2** (`http_tokens = "required"`) và ổ đĩa root được **mã hóa** (EBS encryption) trong bản Terraform.
- Không đưa thông tin nhạy cảm lên Git: `terraform.tfvars`, `*.tfstate*`, `*.pem`, `.terraform/` đều nằm trong `.gitignore`.

## 12. Dọn dẹp

Sau khi kiểm tra xong, xóa toàn bộ tài nguyên để không bị tính phí (NAT Gateway và Elastic IP tính phí khi tồn tại).

**Terraform** (chạy trong thư mục `Terraform`):

```powershell
terraform destroy
terraform state list
```

**CloudFormation:**

```powershell
aws cloudformation delete-stack --stack-name <tên-stack> --region us-east-1
aws cloudformation wait stack-delete-complete --stack-name <tên-stack> --region us-east-1
```

Kiểm tra không còn sót tài nguyên:

```powershell
aws ec2 describe-nat-gateways --region us-east-1 --query "NatGateways[].[NatGatewayId,State]" --output table
aws ec2 describe-addresses --region us-east-1
```

## 13. Lỗi thường gặp

| Lỗi | Nguyên nhân và cách xử lý |
|---|---|
| `UnauthorizedOperation` khi tạo VPC | IAM user thiếu quyền, hoặc đang dùng sai region. Kiểm tra quyền của IAM user, `region` trong `terraform.tfvars`, tham số `--region` và biến môi trường `AWS_REGION` |
| `InvalidKeyPair.NotFound` | Key Pair `lab01-key` chưa tồn tại ở `us-east-1`. Tạo lại đúng region (mục 6.2) |
| `Permission denied (publickey)` | Sai user hoặc sai file key. AMI Ubuntu dùng user `ubuntu`, không phải `ec2-user` |
| SSH `Connection timed out` | IP hiện tại không khớp `my_ip`, đang bật VPN, hoặc mạng chặn port 22. Lấy lại IP trên trang What Is My IP, cập nhật `my_ip` rồi apply/deploy lại |
| `InvalidClientTokenId` hoặc lỗi xác thực | Access Key sai hoặc đã bị vô hiệu hóa. Chạy lại `aws configure` với key đúng (mục 6.1) |
| Stack CloudFormation ở `ROLLBACK_COMPLETE` | Tạo stack thất bại. Xem lỗi bằng `aws cloudformation describe-stack-events --stack-name <tên-stack>`, xóa stack rồi tạo lại |
| Chạy Terraform ở sai thư mục | Luôn `cd` vào thư mục `Terraform` trước khi chạy lệnh, nếu không sẽ sinh ra file state thừa ở thư mục khác |
