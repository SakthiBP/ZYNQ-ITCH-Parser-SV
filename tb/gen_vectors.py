import struct
import math
import random

def create_add_order(stock_id, side, price):
    msg_type = "A".encode("ascii")
    stock_locate = stock_id.to_bytes(2,"big")
    tracking_num = (0).to_bytes(2,"big")
    timestamp = (0).to_bytes(6,"big")
    order_ref = (0).to_bytes(8,"big")
    buy_sell_ind = side.encode("ascii")
    shares = (100).to_bytes(4,"big")
    stock_ticker = "AMZN    ".encode("ascii")
    price = price.to_bytes(4,"big")
    padding = (0).to_bytes(4,"big")

    msg = msg_type + stock_locate + tracking_num + timestamp + order_ref + buy_sell_ind + shares + stock_ticker + price + padding

    beats = []

    for i in range(0, 40, 8):
        beats.append(msg[i:i+8].hex())
        
        
    return beats

print(create_add_order(1, "S", 1400000))


def expected_trigger(side, price, target_price):
    if (side == "S") and (price <= target_price):
        return 1
    else:
        return 0