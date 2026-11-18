output "vpc_id" {
  value = aws_vpc.main.id
}

output "subnet_ids" {
  value = {
    public  = aws_subnet.public.id
    private = aws_subnet.private.id
  }
}

output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}
