#!/usr/bin/env python3
import argparse
import math
import time

import rclpy
from geometry_msgs.msg import PoseStamped
from rclpy.node import Node
from sensor_msgs.msg import JointState

from robo_orchard_teleop_ros2.ik import IkOptimizer


class StateReader(Node):
    def __init__(self, joint_topic: str, pose_topic: str):
        super().__init__("piper_ik_alignment_check")
        self.joint_state = None
        self.ee_pose = None
        self.create_subscription(
            JointState, joint_topic, self._on_joint_state, 1
        )
        self.create_subscription(PoseStamped, pose_topic, self._on_ee_pose, 1)

    def _on_joint_state(self, msg: JointState) -> None:
        self.joint_state = msg

    def _on_ee_pose(self, msg: PoseStamped) -> None:
        self.ee_pose = msg


def parse_args():
    parser = argparse.ArgumentParser()
    parser.add_argument("--urdf", required=True)
    parser.add_argument("--ee-link", default="link6")
    parser.add_argument("--joint-topic", default="/robot/right/joint_state")
    parser.add_argument("--pose-topic", default="/robot/right/ee_pose")
    parser.add_argument("--timeout", type=float, default=5.0)
    parser.add_argument("--max-delta", type=float, default=0.05)
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    rclpy.init()
    node = StateReader(args.joint_topic, args.pose_topic)
    deadline = time.monotonic() + args.timeout
    try:
        while (
            node.joint_state is None or node.ee_pose is None
        ) and time.monotonic() < deadline:
            rclpy.spin_once(node, timeout_sec=0.1)

        if node.joint_state is None or node.ee_pose is None:
            print("Timed out waiting for Piper joint_state and ee_pose")
            return 2

        seed = list(node.joint_state.position[:6])
        if len(seed) != 6 or not all(math.isfinite(value) for value in seed):
            print(f"Invalid six-joint seed: {seed}")
            return 2

        solver = IkOptimizer(
            urdf_path=args.urdf,
            base_link="base_link",
            ee_link=args.ee_link,
            clip_to_limit=True,
            logger=node.get_logger(),
        )
        solution = solver.solve(node.ee_pose.pose, seed)
        if solution is None:
            print("IK could not reproduce the current real-arm pose")
            return 1

        deltas = [abs(actual - solved) for actual, solved in zip(seed, solution)]
        max_delta = max(deltas)
        print(f"measured={seed}")
        print(f"ik_solution={solution}")
        print(f"joint_deltas={deltas}")
        print(f"max_joint_delta={max_delta:.6f} rad")
        if max_delta > args.max_delta:
            print(
                f"IK alignment exceeds {args.max_delta:.6f} rad; "
                "do not enable VR control"
            )
            return 1
        print("IK alignment check: OK")
        return 0
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == "__main__":
    raise SystemExit(main())
