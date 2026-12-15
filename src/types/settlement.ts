export interface MemberBalance {
  memberId: number
  balance: number
}

export interface Transfer {
  fromMemberId: number
  toMemberId: number
  amount: number
}

export interface Settlement extends Transfer {
  id: string
  createdAt: string
}
