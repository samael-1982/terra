provider "aws" {
  region = "eu-central-1"
}

# ---------- VPC ----------
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

# ---------- Public Subnet ----------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  availability_zone       = "eu-central-1a"
}

# ---------- Internet Gateway ----------
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
}

# ---------- Route Table ----------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
}

resource "aws_route" "internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ---------- Security Group ----------
resource "aws_security_group" "server_sg" {
  name   = "server-sg"
  vpc_id = aws_vpc.main.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["93.105.10.180/32"]
  }

  ingress {
    description = "HTTP (nginx)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- AMI ----------
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

# ---------- EC2 ----------
resource "aws_instance" "server" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t3.micro"

  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = false

  vpc_security_group_ids = [aws_security_group.server_sg.id]

  key_name = "my-key"

  user_data_replace_on_change = true

  user_data = <<-EOF
#!/bin/bash
yum update -y
yum install -y git curl gcc-c++ make python3

# install nginx
amazon-linux-extras enable nginx1
yum install -y nginx

cat >/etc/nginx/conf.d/backend.conf <<'NGINX'
server {
    listen 80;
    server_name devopsnikita.duckdns.org _;

    location /points {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
NGINX

nginx -t
systemctl start nginx
systemctl enable nginx

# install node for ec2-user
if [ ! -s /home/ec2-user/.nvm/nvm.sh ]; then
  sudo -u ec2-user bash -lc 'curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash'
fi
sudo -u ec2-user bash -lc 'source /home/ec2-user/.nvm/nvm.sh && nvm install 16.20.2 && nvm alias default 16.20.2'

# clone backend
cd /home/ec2-user
if [ ! -d js-backend ]; then
  git clone https://github.com/samael-1982/js-backend.git
fi
chown -R ec2-user:ec2-user /home/ec2-user/js-backend
cd js-backend
sudo -u ec2-user bash -lc 'source /home/ec2-user/.nvm/nvm.sh && cd /home/ec2-user/js-backend && npm install'

# start backend as a managed service
cat >/etc/systemd/system/js-backend.service <<'SERVICE'
[Unit]
Description=Node.js backend
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=ec2-user
Group=ec2-user
Environment=HOME=/home/ec2-user
Environment=PORT=3000
WorkingDirectory=/home/ec2-user/js-backend
ExecStart=/home/ec2-user/.nvm/versions/node/v16.20.2/bin/node server.js
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
SERVICE

systemctl daemon-reload
systemctl enable js-backend
systemctl restart js-backend
EOF

  tags = {
    Name = "single-server-nginx-backend"
  }
}

resource "aws_eip" "server" {
  domain = "vpc"
}

resource "aws_eip_association" "server" {
  instance_id   = aws_instance.server.id
  allocation_id = aws_eip.server.id
}
